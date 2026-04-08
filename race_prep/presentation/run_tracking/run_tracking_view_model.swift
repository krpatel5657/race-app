import Foundation
import SwiftData
import Combine
import RacePrepShared

enum RunTrackingState {
    case idle
    case waiting_for_gps
    case active
    case paused
    case ended
}

@MainActor
final class RunTrackingViewModel: ObservableObject {
    @Published var state: RunTrackingState = .idle
    @Published var elapsed_seconds: Int = 0
    @Published var distance_miles: Double = 0
    @Published var current_pace_secs_per_mile: Double = 0
    @Published var avg_pace_secs_per_mile: Double = 0
    @Published var current_segment: WorkoutSegment? = nil
    @Published var split_count: Int = 0
    @Published var latest_cue: CoachingCue? = nil
    @Published var heart_rate_bpm: Double? = nil
    @Published var heart_rate_zone: HeartRateZone? = nil

    private var gps_service: GPSTrackingProtocol
    private var healthkit_adapter: HealthKitAdapterProtocol
    private var sync_service: SupabaseSyncServiceProtocol
    private var coaching_engine: CoachingRulesEngineProtocol
    private var speech_service: SpeechCueServiceProtocol
    private var haptic_service: HapticServiceProtocol
    private var rate_limiter: CueRateLimiter
    private var coaching_policy: CoachingPolicy

    private var timer: Timer?
    private var last_location_time: Date?
    private var last_distance_for_pace: Double = 0
    private var last_time_for_pace: Date?
    private var start_time: Date?
    private var pause_start: Date?
    private var total_paused_seconds: Int = 0
    private var gps_lost_duration: TimeInterval = 0
    private var previous_distance_miles: Double = 0
    private var previous_hr_zone: HeartRateZone? = nil
    private var hr_query_token: HKQuery?
    private var audio_interruption_observer: NSObjectProtocol?

    // Associated planned workout (nil for unplanned runs)
    var planned_workout: WorkoutModel?
    private var user_id: String

    init(
        user_id: String,
        gps_service: GPSTrackingProtocol = GPSTrackingService(),
        healthkit_adapter: HealthKitAdapterProtocol = HealthKitAdapter(),
        sync_service: SupabaseSyncServiceProtocol = SupabaseSyncService(),
        coaching_engine: CoachingRulesEngineProtocol = CoachingRulesEngine(),
        speech_service: SpeechCueServiceProtocol = SpeechCueService(),
        haptic_service: HapticServiceProtocol = HapticService(),
        coaching_policy: CoachingPolicy = .default
    ) {
        self.user_id = user_id
        self.gps_service = gps_service
        self.healthkit_adapter = healthkit_adapter
        self.sync_service = sync_service
        self.coaching_engine = coaching_engine
        self.speech_service = speech_service
        self.haptic_service = haptic_service
        self.coaching_policy = coaching_policy
        self.rate_limiter = CueRateLimiter(
            minimum_interval_seconds: TimeInterval(coaching_policy.minimum_cue_interval_seconds)
        )

        self.gps_service.on_location_update = { [weak self] location in
            Task { await self?.handle_location_update(location) }
        }
    }

    // MARK: - State transitions

    func start_run() {
        guard state == .idle else { return }
        state = .waiting_for_gps
        start_time = Date()
        rate_limiter.reset_all()
        configure_audio()
        gps_service.start()
        start_heart_rate_stream()
        start_timer()
    }

    func pause_run() {
        guard state == .active else { return }
        state = .paused
        pause_start = Date()
        gps_service.pause()
    }

    func resume_run() {
        guard state == .paused else { return }
        if let ps = pause_start {
            total_paused_seconds += Int(Date().timeIntervalSince(ps))
        }
        state = .active
        gps_service.resume()
    }

    func end_run(context: ModelContext) {
        guard state == .active || state == .paused else { return }
        state = .ended
        timer?.invalidate()
        speech_service.stop()
        stop_heart_rate_stream()
        AudioSessionConfigurator.deactivate()

        let locations = gps_service.stop()
        let end_time = Date()
        let duration = Int(end_time.timeIntervalSince(start_time ?? end_time)) - total_paused_seconds
        let polyline = PolylineEncoder.encode(locations.map { $0.coordinate })

        let run = CompletedRunModel(
            user_id: user_id,
            started_at: start_time ?? end_time,
            ended_at: end_time,
            actual_distance_miles: distance_miles,
            actual_duration_seconds: max(duration, 0),
            workout_id: planned_workout?.id,
            route_polyline: polyline.isEmpty ? nil : polyline
        )
        context.insert(run)
        planned_workout?.is_completed = true
        planned_workout?.completed_run = run
        try? context.save()

        Task {
            await healthkit_adapter.write_workout(run)
            await sync_service.sync_completed_run(run)
        }
    }

    // MARK: - Coaching

    private func fire_coaching_cues(update: RunUpdate) {
        guard coaching_policy.cue_type != "none" else { return }

        let raw_cues = coaching_engine.evaluate(update: update, policy: coaching_policy)
        let allowed = rate_limiter.filter(raw_cues)

        for cue in allowed {
            latest_cue = cue
            haptic_service.trigger_for(cue)
            if coaching_policy.cue_type == "voice" {
                speech_service.speak(cue, style: coaching_policy.coaching_style)
            }
        }
    }

    // MARK: - Audio session

    private func configure_audio() {
        AudioSessionConfigurator.configure_for_coaching()
        audio_interruption_observer = AudioSessionConfigurator.observe_interruptions { [weak self] resumed in
            guard let self else { return }
            if !resumed {
                // Phone call started — speech will be interrupted, nothing to do
            }
            // Resumed — session already reactivated in the configurator
        }
    }

    // MARK: - Heart rate

    private func start_heart_rate_stream() {
        hr_query_token = healthkit_adapter.stream_heart_rate { [weak self] bpm in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.heart_rate_bpm = bpm
                // resolve zone
                let max_hr = HeartRateZone.max_hr_from_age_range("25-34") // TODO: use real profile age
                let new_zone = HeartRateZone.zone(for: bpm, max_hr: max_hr)
                self.previous_hr_zone = self.heart_rate_zone
                self.heart_rate_zone = new_zone
            }
        }
    }

    private func stop_heart_rate_stream() {
        // HKQuery doesn't need explicit stop for AnchoredObjectQuery in our use case;
        // deallocation of the query stops delivery.
        hr_query_token = nil
    }

    // MARK: - Timer

    private func start_timer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let start = self.start_time,
                      self.state == .active || self.state == .waiting_for_gps
                else { return }
                self.elapsed_seconds = Int(Date().timeIntervalSince(start)) - self.total_paused_seconds
            }
        }
    }

    // MARK: - Location handling

    private func handle_location_update(_ location: CLLocation) {
        if state == .waiting_for_gps {
            state = .active
        }
        guard state == .active else { return }

        last_location_time = Date()
        gps_lost_duration = 0

        let new_distance = distance_miles + location_delta_miles(location)
        let old_distance = distance_miles
        distance_miles = new_distance

        // Current pace (rolling window using recent delta ≥5s)
        if let last_time = last_time_for_pace {
            let dt = Date().timeIntervalSince(last_time)
            if dt >= 5 {
                let dd = new_distance - last_distance_for_pace
                current_pace_secs_per_mile = dd > 0
                    ? PaceCalculator.currentPace(recentDistanceMiles: dd, recentDurationSeconds: dt)
                    : current_pace_secs_per_mile
                last_distance_for_pace = new_distance
                last_time_for_pace = Date()
            }
        } else {
            last_time_for_pace = Date()
            last_distance_for_pace = new_distance
        }

        avg_pace_secs_per_mile = PaceCalculator.avgPace(
            distanceMiles: distance_miles,
            durationSeconds: elapsed_seconds
        )

        if let crossed = PaceCalculator.crossedMileBoundary(oldMiles: old_distance, newMiles: new_distance) {
            split_count = crossed
        }

        // Build coaching update and fire cues
        let target_pace = planned_workout.flatMap {
            $0.planned_pace_min_secs.map(Double.init)
        } ?? 0

        let coaching_update = RunUpdate(
            current_pace_secs_per_mile: current_pace_secs_per_mile,
            target_pace_secs_per_mile: target_pace,
            pace_tolerance_secs: 15,
            distance_miles: new_distance,
            elapsed_seconds: TimeInterval(elapsed_seconds),
            heart_rate_bpm: heart_rate_bpm,
            current_segment_index: nil,
            heart_rate_zone: heart_rate_zone,
            previous_hr_zone: previous_hr_zone,
            previous_distance_miles: old_distance
        )
        fire_coaching_cues(update: coaching_update)

        previous_distance_miles = new_distance
    }

    private var last_processed_location: CLLocation?

    private func location_delta_miles(_ new_location: CLLocation) -> Double {
        guard let last = last_processed_location else {
            last_processed_location = new_location
            return 0
        }
        let delta = last.distance(from: new_location) / 1609.344
        last_processed_location = new_location
        return delta
    }
}
