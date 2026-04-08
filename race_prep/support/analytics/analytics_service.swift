import Foundation

// MARK: - Event taxonomy
// All track() calls must use an AnalyticsEvent value — no raw strings at call sites.

enum AnalyticsEvent {
    case onboarding_completed(experience_level: String)
    case goal_created(race_type: String, weeks_to_race: Int)
    case plan_generated(weeks_total: Int, experience_level: String)
    case run_started(has_planned_workout: Bool)
    case run_completed(distance_miles: Double, duration_seconds: Int, was_planned: Bool)
    case coaching_cue_triggered(cue_type: String, coaching_style: String)
    case preference_updated_nlp
    case preference_updated_settings
    case achievement_earned(badge_id: String)
    case plan_adapted(reason: String, missed_count: Int)
    case feasibility_result(result: String, race_type: String)

    var name: String {
        switch self {
        case .onboarding_completed:     return "onboarding_completed"
        case .goal_created:             return "goal_created"
        case .plan_generated:           return "plan_generated"
        case .run_started:              return "run_started"
        case .run_completed:            return "run_completed"
        case .coaching_cue_triggered:   return "coaching_cue_triggered"
        case .preference_updated_nlp:   return "preference_updated_nlp"
        case .preference_updated_settings: return "preference_updated_settings"
        case .achievement_earned:       return "achievement_earned"
        case .plan_adapted:             return "plan_adapted"
        case .feasibility_result:       return "feasibility_result"
        }
    }

    var properties: [String: Any] {
        switch self {
        case .onboarding_completed(let xp):
            return ["experience_level": xp]
        case .goal_created(let race, let weeks):
            return ["race_type": race, "weeks_to_race": weeks]
        case .plan_generated(let weeks, let xp):
            return ["weeks_total": weeks, "experience_level": xp]
        case .run_started(let planned):
            return ["has_planned_workout": planned]
        case .run_completed(let dist, let dur, let planned):
            return ["distance_miles": dist, "duration_seconds": dur, "was_planned": planned]
        case .coaching_cue_triggered(let type, let style):
            return ["cue_type": type, "coaching_style": style]
        case .preference_updated_nlp, .preference_updated_settings:
            return [:]
        case .achievement_earned(let badge):
            return ["badge_id": badge]
        case .plan_adapted(let reason, let count):
            return ["reason": reason, "missed_count": count]
        case .feasibility_result(let result, let race):
            return ["result": result, "race_type": race]
        }
    }
}

// MARK: - Protocol

protocol AnalyticsServiceProtocol {
    func track(_ event: AnalyticsEvent)
    func identify(user_id: String)
    func reset()
}

// MARK: - PostHog implementation

import PostHog

final class PostHogAnalyticsService: AnalyticsServiceProtocol {

    static let shared = PostHogAnalyticsService()

    private init() {}

    func configure() {
        let config = PostHogConfig(
            apiKey: AppConfig.posthog_api_key,
            host: AppConfig.posthog_host
        )
        // Never include GPS or PII in events
        PostHogSDK.shared.setup(config)
    }

    func track(_ event: AnalyticsEvent) {
        PostHogSDK.shared.capture(event.name, properties: event.properties)
    }

    func identify(user_id: String) {
        // Use an opaque ID — no email, no name
        PostHogSDK.shared.identify(user_id)
    }

    func reset() {
        PostHogSDK.shared.reset()
    }
}

// MARK: - Mock (for tests — records events without network calls)

final class MockAnalyticsService: AnalyticsServiceProtocol {
    var tracked: [AnalyticsEvent] = []
    var identified_id: String?

    func track(_ event: AnalyticsEvent) {
        tracked.append(event)
    }

    func identify(user_id: String) {
        identified_id = user_id
    }

    func reset() {
        tracked.removeAll()
        identified_id = nil
    }
}
