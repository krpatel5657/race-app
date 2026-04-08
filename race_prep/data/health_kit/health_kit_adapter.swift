import HealthKit
import Foundation

protocol HealthKitAdapterProtocol {
    func request_authorization() async -> Bool
    func write_workout(_ run: CompletedRunModel) async
    func read_recent_workouts(since date: Date) async throws -> [HKWorkout]
    func stream_heart_rate(handler: @escaping (Double) -> Void) -> HKQuery?
    func read_calories(for workout: HKWorkout) async throws -> Double
}

final class HealthKitAdapter: HealthKitAdapterProtocol {
    private let store = HKHealthStore()

    private let read_types: Set<HKObjectType> = {
        var types: Set<HKObjectType> = [HKObjectType.workoutType()]
        let qty_ids: [HKQuantityTypeIdentifier] = [
            .heartRate, .activeEnergyBurned, .distanceWalkingRunning, .stepCount
        ]
        qty_ids.compactMap { HKObjectType.quantityType(forIdentifier: $0) }.forEach { types.insert($0) }
        return types
    }()

    private let write_types: Set<HKSampleType> = {
        var types: Set<HKSampleType> = [HKObjectType.workoutType()]
        let qty_ids: [HKQuantityTypeIdentifier] = [.activeEnergyBurned, .distanceWalkingRunning]
        qty_ids.compactMap { HKObjectType.quantityType(forIdentifier: $0) }.forEach { types.insert($0) }
        return types
    }()

    // MARK: - Authorization

    func request_authorization() async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else { return false }
        do {
            try await store.requestAuthorization(toShare: write_types, read: read_types)
            return store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized
        } catch {
            return false
        }
    }

    // MARK: - Write workout

    func write_workout(_ run: CompletedRunModel) async {
        guard HKHealthStore.isHealthDataAvailable() else { return }

        // TRAP: check per-type authorization — HealthKit is not all-or-nothing
        let workout_type = HKObjectType.workoutType()
        guard store.authorizationStatus(for: workout_type) == .sharingAuthorized else { return }

        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .running
        configuration.locationType = .outdoor

        let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: .local())

        do {
            try await builder.beginCollection(at: run.started_at)

            // Distance sample
            if let distance_type = HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning) {
                let distance_qty = HKQuantity(unit: .mile(), doubleValue: run.actual_distance_miles)
                let distance_sample = HKQuantitySample(
                    type: distance_type,
                    quantity: distance_qty,
                    start: run.started_at,
                    end: run.ended_at
                )
                try await builder.addSamples([distance_sample])
            }

            // Calories sample
            if let calories = run.calories,
               let energy_type = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) {
                let energy_qty = HKQuantity(unit: .kilocalorie(), doubleValue: calories)
                let energy_sample = HKQuantitySample(
                    type: energy_type,
                    quantity: energy_qty,
                    start: run.started_at,
                    end: run.ended_at
                )
                try await builder.addSamples([energy_sample])
            }

            try await builder.endCollection(at: run.ended_at)
            let workout = try await builder.finishWorkout()
            run.healthkit_uuid = workout.uuid.uuidString
        } catch {
            // Log but don't surface — HealthKit write failure is non-fatal
            print("[HealthKit] Write failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Read workouts

    func read_recent_workouts(since date: Date) async throws -> [HKWorkout] {
        guard HKHealthStore.isHealthDataAvailable() else { return [] }

        let predicate = HKQuery.predicateForSamples(withStart: date, end: nil)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: HKObjectType.workoutType(),
                predicate: predicate,
                limit: 100,
                sortDescriptors: [sort]
            ) { _, samples, error in
                if let error { continuation.resume(throwing: error); return }
                continuation.resume(returning: (samples as? [HKWorkout]) ?? [])
            }
            store.execute(query)
        }
    }

    // MARK: - Heart rate stream

    func stream_heart_rate(handler: @escaping (Double) -> Void) -> HKQuery? {
        guard let hr_type = HKQuantityType.quantityType(forIdentifier: .heartRate),
              store.authorizationStatus(for: hr_type) != .notDetermined
        else { return nil }

        var anchor: HKQueryAnchor? = nil
        let query = HKAnchoredObjectQuery(
            type: hr_type,
            predicate: nil,
            anchor: anchor,
            limit: HKObjectQueryNoLimit
        ) { _, samples, _, new_anchor, _ in
            anchor = new_anchor
            guard let qty_samples = samples as? [HKQuantitySample] else { return }
            for sample in qty_samples {
                let bpm = sample.quantity.doubleValue(for: HKUnit(from: "count/min"))
                handler(bpm)
            }
        }
        query.updateHandler = { _, samples, _, new_anchor, _ in
            anchor = new_anchor
            guard let qty_samples = samples as? [HKQuantitySample] else { return }
            for sample in qty_samples {
                let bpm = sample.quantity.doubleValue(for: HKUnit(from: "count/min"))
                handler(bpm)
            }
        }
        store.execute(query)
        return query
    }

    // MARK: - Read calories

    func read_calories(for workout: HKWorkout) async throws -> Double {
        return workout.totalEnergyBurned?.doubleValue(for: .kilocalorie()) ?? 0.0
    }
}

// MARK: - Mock

final class MockHealthKitAdapter: HealthKitAdapterProtocol {
    var authorization_result = true
    var write_was_called = false
    var simulated_hr_values: [Double] = []

    func request_authorization() async -> Bool { authorization_result }

    func write_workout(_ run: CompletedRunModel) async {
        write_was_called = true
        run.healthkit_uuid = UUID().uuidString
    }

    func read_recent_workouts(since date: Date) async throws -> [HKWorkout] { [] }

    func stream_heart_rate(handler: @escaping (Double) -> Void) -> HKQuery? {
        for bpm in simulated_hr_values { handler(bpm) }
        return nil
    }

    func read_calories(for workout: HKWorkout) async throws -> Double { 0 }
}
