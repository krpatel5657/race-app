import Foundation

protocol NLPParserClientProtocol {
    func parse(text: String, current_preferences: CoachingPreferencesModel) async throws -> PreferencePatchDTO
}

enum NLPParserError: LocalizedError {
    case network(Error)
    case invalid_response
    case empty_patch

    var errorDescription: String? {
        switch self {
        case .network(let e):   return "Network error: \(e.localizedDescription)"
        case .invalid_response: return "The server returned an unrecognized response."
        case .empty_patch:      return "No changes were detected in your message."
        }
    }
}

final class NLPParserClient: NLPParserClientProtocol {

    private let supabase = SupabaseClientProvider.shared

    func parse(text: String, current_preferences: CoachingPreferencesModel) async throws -> PreferencePatchDTO {
        let request_body = NLPParseRequestDTO(
            raw_text: text,
            current_preferences: CoachingPreferencesDTO(
                alert_too_fast: current_preferences.alert_too_fast,
                alert_too_slow: current_preferences.alert_too_slow,
                alert_splits: current_preferences.alert_splits,
                alert_intervals: current_preferences.alert_intervals,
                alert_distance_markers: current_preferences.alert_distance_markers,
                alert_hr_zones: current_preferences.alert_hr_zones,
                cue_type: current_preferences.cue_type,
                coaching_style: current_preferences.coaching_style,
                minimum_cue_interval_seconds: current_preferences.minimum_cue_interval_seconds,
                pace_too_fast_threshold_secs: current_preferences.pace_too_fast_threshold_secs,
                pace_too_slow_threshold_secs: current_preferences.pace_too_slow_threshold_secs
            )
        )

        do {
            let response: PreferencePatchDTO = try await supabase.functions
                .invoke("parse_nlp_preferences", options: .init(body: request_body))
            guard !response.is_empty else { throw NLPParserError.empty_patch }
            return response
        } catch let err as NLPParserError {
            throw err
        } catch {
            throw NLPParserError.network(error)
        }
    }
}

// MARK: - Mock

final class MockNLPParserClient: NLPParserClientProtocol {
    var result: Result<PreferencePatchDTO, Error> = .success(
        PreferencePatchDTO(
            alert_too_fast: false,
            alert_too_slow: nil,
            alert_splits: nil,
            alert_intervals: nil,
            alert_distance_markers: nil,
            alert_hr_zones: nil,
            cue_type: nil,
            coaching_style: nil,
            minimum_cue_interval_seconds: nil,
            pace_too_fast_threshold_secs: nil,
            pace_too_slow_threshold_secs: nil
        )
    )

    func parse(text: String, current_preferences: CoachingPreferencesModel) async throws -> PreferencePatchDTO {
        switch result {
        case .success(let patch): return patch
        case .failure(let err):   throw err
        }
    }
}
