import Foundation

/// Canonical workout type identifiers shared across app and extensions.
public enum WorkoutType: String, CaseIterable, Codable {
    case easy = "easy"
    case long = "long"
    case tempo = "tempo"
    case intervals = "intervals"
    case recovery = "recovery"
    case rest = "rest"
    case cross_training = "cross_training"
    case strength = "strength"

    public var is_hard_effort: Bool {
        switch self {
        case .tempo, .intervals: return true
        default: return false
        }
    }

    public var counts_as_run: Bool {
        switch self {
        case .rest, .cross_training, .strength: return false
        default: return true
        }
    }

    public var display_name: String {
        switch self {
        case .easy: return "Easy Run"
        case .long: return "Long Run"
        case .tempo: return "Tempo Run"
        case .intervals: return "Intervals"
        case .recovery: return "Recovery Run"
        case .rest: return "Rest Day"
        case .cross_training: return "Cross-Training"
        case .strength: return "Strength"
        }
    }
}

/// Canonical race type identifiers.
public enum RaceType: String, CaseIterable, Codable {
    case five_k = "5k"
    case ten_k = "10k"
    case half_marathon = "half_marathon"
    case marathon = "marathon"
    case custom = "custom"

    public var display_name: String {
        switch self {
        case .five_k: return "5K"
        case .ten_k: return "10K"
        case .half_marathon: return "Half Marathon"
        case .marathon: return "Marathon"
        case .custom: return "Custom"
        }
    }

    public var distance_miles: Double? {
        switch self {
        case .five_k: return 3.107
        case .ten_k: return 6.214
        case .half_marathon: return 13.109
        case .marathon: return 26.219
        case .custom: return nil
        }
    }

    public var minimum_training_weeks: Int {
        switch self {
        case .five_k: return 8
        case .ten_k: return 10
        case .half_marathon: return 14
        case .marathon: return 18
        case .custom: return 8
        }
    }
}
