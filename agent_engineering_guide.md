# Race Prep — Agent Engineering Guide

This is the primary implementation specification for a Claude agent building the Race Prep iOS app from scratch. Every step is atomic and testable. Complete each step fully before proceeding to the next. When a step is marked **[DECISION]**, log the chosen value and reasoning to `DECISIONS.md` before continuing.

---

## Section 1 — How to Use This Guide

### Conventions

- **[DECISION]** — An architectural choice that must be recorded in `DECISIONS.md` with the chosen value and a one-sentence rationale.
- **[TRAP]** — A known implementation pitfall that will cause silent failures or hard-to-debug crashes if missed.
- **[GATE]** — A phase boundary. Do not proceed past a gate until all steps in the prior phase compile and pass their acceptance criteria.
- **Steps are numbered globally** (1–61). Reference step numbers in commit messages and DECISIONS.md for traceability.

### DECISIONS.md format

Each entry:
```
## Decision N — <title>
**Chosen:** <value>
**Rationale:** <one sentence>
**Step:** <step number where decision was made>
```

### Phase gates

- **Gate 1 (after step 13):** Supabase dev project runs locally. All five Edge Functions deploy and return valid responses to `curl` test requests. SwiftData `ModelContainer` initializes without error in a blank iOS simulator run.
- **Gate 2 (after step 33):** A user can sign up, complete onboarding, set a goal, view a generated plan, record a run (GPS or manual), and see the run in history — all without crash.
- **Gate 3 (after step 50):** Live coaching cues fire during a run. NLP preference update changes stored preferences. Stats dashboard populates from completed runs.
- **Gate 4 (after step 61):** All Section 20 acceptance criteria pass. Xcode Cloud build succeeds. TestFlight build is uploaded.

---

## Section 2 — Repository Structure

Create this exact directory layout at project initialization:

```
RacePrep/
  App/
    RacePrepApp.swift          — @main entry, ModelContainer setup, SupabaseClientProvider init
    RootView.swift             — auth-gated navigation root
  Presentation/
    Auth/
    Onboarding/
    GoalSetup/
    Dashboard/
    PlanView/
    WorkoutDetail/
    RunTracking/
    LiveCoaching/
    Stats/
    Customization/
    Settings/
    Shared/                    — reusable SwiftUI components, ViewModifiers, design tokens
  Domain/
    FeasibilityEngine/
    TrainingPlanEngine/
    CoachingRulesEngine/
    AchievementEngine/
  Data/
    Models/                    — SwiftData @Model classes
    DTOs/                      — Codable structs for API serialization (never Codable on @Model)
    HealthKit/
    GPS/
    Sync/
    NLP/
  Customization/
    Preferences/               — CoachingPreferences, PlanPreferences, NotificationPreferences, MotivationPreferences
    PolicyEvaluator/
  Support/
    Extensions/
    Constants/
    Logging/
    Analytics/
  Resources/
    Assets.xcassets
    Localizable.strings
Supabase/
  config.toml
  migrations/
    0001_initial_schema.sql
  functions/
    evaluate-feasibility/
      index.ts
    generate-training-plan/
      index.ts
    adapt-plan/
      index.ts
    parse-nlp-preferences/
      index.ts
    generate-recap/
      index.ts
  shared/
    vdot.ts                    — shared VDOT calculation utilities
    types.ts                   — shared TypeScript types
Tests/
  Unit/
  Integration/
  UI/
```

---

## Section 3 — Tech Stack and Dependencies

### iOS deployment target

**iOS 17.0 minimum.** SwiftData requires iOS 17. Do not lower this target. [DECISION #1]

### Swift Package Manager dependencies

Add all packages via Xcode's package manager (File → Add Package Dependencies). Pin to exact minor versions.

```swift
// Package.swift dependencies (or add via Xcode UI)
.package(url: "https://github.com/supabase/supabase-swift", from: "2.0.0"),
.package(url: "https://github.com/google/GoogleSignIn-iOS", from: "7.0.0"),
.package(url: "https://github.com/getsentry/sentry-cocoa", from: "8.0.0"),
.package(url: "https://github.com/PostHog/posthog-ios", from: "3.0.0"),
```

### Analytics vendor [DECISION #2]

**Choose PostHog.** Rationale: open-source, self-hostable, strong iOS SDK, simpler pricing at indie scale, no Google dependency chain. Alternative considered: Amplitude.

### Crash reporting vendor [DECISION #3]

**Choose Sentry.** Rationale: no Firebase dependency chain, clean Swift SDK, superior release health tracking. Alternative considered: Firebase Crashlytics.

### Xcode targets

- `RacePrep` — main iOS app
- `RacePrepWidgetExtension` — WidgetKit Today widget
- `RacePrepTests` — unit + integration tests
- `RacePrepUITests` — UI tests

### Shared utilities module

Create a local Swift package `RacePrepShared` embedded in the repo for code shared across the main app and extensions:

```
RacePrepShared/
  Sources/RacePrepShared/
    PolylineEncoder.swift
    PaceCalculator.swift
    WorkoutTypeDefinitions.swift
```

Reference this package in both `RacePrep` and `RacePrepWidgetExtension` targets. Do not duplicate these utilities.

---

## Section 4 — Environment Configuration

### .xcconfig pattern

Create three configuration files (do not commit values — use `.xcconfig.example` as a template):

```
Configuration/
  Dev.xcconfig
  Staging.xcconfig
  Prod.xcconfig
  Dev.xcconfig.example    — committed to source control, values replaced with placeholders
```

Each `.xcconfig` file:

```
SUPABASE_URL = https://your-project.supabase.co
SUPABASE_ANON_KEY = your-anon-key
GOOGLE_CLIENT_ID = your-client-id.apps.googleusercontent.com
SENTRY_DSN = https://key@sentry.io/project
POSTHOG_API_KEY = phc_your_key
POSTHOG_HOST = https://app.posthog.com
```

### Wire to Info.plist

Add these keys to `Info.plist`, reading from `.xcconfig`:

```xml
<key>SupabaseURL</key>
<string>$(SUPABASE_URL)</string>
<key>SupabaseAnonKey</key>
<string>$(SUPABASE_ANON_KEY)</string>
<key>GoogleClientID</key>
<string>$(GOOGLE_CLIENT_ID)</string>
<key>SentryDSN</key>
<string>$(SENTRY_DSN)</string>
<key>PostHogAPIKey</key>
<string>$(POSTHOG_API_KEY)</string>
<key>PostHogHost</key>
<string>$(POSTHOG_HOST)</string>
```

### Read in Swift

```swift
// Support/Constants/AppConfig.swift
enum AppConfig {
    static let supabaseURL = URL(string: Bundle.main.infoDictionary!["SupabaseURL"] as! String)!
    static let supabaseAnonKey = Bundle.main.infoDictionary!["SupabaseAnonKey"] as! String
    static let googleClientID = Bundle.main.infoDictionary!["GoogleClientID"] as! String
    static let sentryDSN = Bundle.main.infoDictionary!["SentryDSN"] as! String
    static let postHogAPIKey = Bundle.main.infoDictionary!["PostHogAPIKey"] as! String
    static let postHogHost = Bundle.main.infoDictionary!["PostHogHost"] as! String
}
```

### [TRAP] ANTHROPIC_API_KEY

The `ANTHROPIC_API_KEY` must **never** appear in the iOS bundle, `.xcconfig`, or source code. It lives exclusively as a Supabase Edge Function secret set via `supabase secrets set ANTHROPIC_API_KEY=...`. Violation of this rule is a security incident.

---

## Section 5 — Supabase Project Setup

### Step-by-step

1. Create a Supabase project at supabase.com. Note the project URL and anon key.
2. In Auth settings: enable Email provider (confirm email optional for dev). Enable Google OAuth provider. Set redirect URI to: `com.yourapp.raceprep://auth/callback` (replace with actual bundle ID).
3. In Google Cloud Console: create an OAuth 2.0 client ID for iOS. Add the bundle ID. Download `GoogleService-Info.plist` — do **not** commit this file; add to `.gitignore`. Extract the `CLIENT_ID` value into `GOOGLE_CLIENT_ID` in `.xcconfig`.
4. Create a Storage bucket named `routes` (private, authenticated access only).
5. Apply the initial migration (see below).

### Conceptual table structure

**User-owned tables** (RLS policy: `auth.uid() = user_id`):

| Table | Key columns |
|---|---|
| `runner_profiles` | `user_id`, `age_range`, `gender`, `experience_level`, `weekly_mileage`, `training_frequency`, `injury_history`, `available_days`, `coaching_style` |
| `goals` | `user_id`, `race_type`, `goal_type`, `goal_date`, `priority_level`, `feasibility_label`, `target_time_seconds`, `is_active` |
| `training_plans` | `goal_id`, `user_id`, `generated_at`, `weeks_total`, `status` |
| `training_weeks` | `plan_id`, `user_id`, `week_number`, `focus`, `planned_mileage` |
| `workouts` | `week_id`, `user_id`, `day_of_week`, `workout_type`, `planned_distance`, `planned_duration_seconds`, `planned_pace_min`, `planned_pace_max`, `instructions`, `purpose`, `is_edited_by_user` |
| `completed_runs` | `user_id`, `workout_id` (nullable), `started_at`, `ended_at`, `actual_distance`, `actual_duration_seconds`, `avg_pace_seconds`, `calories`, `route_polyline`, `splits_json`, `healthkit_uuid` |
| `coaching_preferences` | `user_id`, `alert_too_fast`, `alert_too_slow`, `alert_splits`, `alert_intervals`, `alert_distance_markers`, `alert_hr_zones`, `cue_type`, `coaching_style`, `cue_frequency_seconds`, `custom_rules_json` |
| `plan_preferences` | `user_id`, `intensity`, `mileage_priority`, `auto_adjust_on_miss`, `preferred_weekdays` |
| `notification_preferences` | `user_id`, `pre_run_reminder_minutes`, `post_run_prompt`, `weekly_recap_day`, `achievement_alerts` |
| `achievements` | `user_id`, `badge_type`, `earned_at`, `metadata_json` |

**Shared reference tables** (read-only, no RLS required):

| Table | Purpose |
|---|---|
| `workout_type_definitions` | Canonical workout types with descriptions |
| `badge_definitions` | Badge types, criteria, display metadata |
| `pace_zone_formulas` | VDOT-based pace zone boundaries |

### RLS policy pattern

Apply to every user-owned table:

```sql
-- Enable RLS
ALTER TABLE <table> ENABLE ROW LEVEL SECURITY;

-- Users can only access their own rows
CREATE POLICY "Users access own data" ON <table>
  FOR ALL USING (auth.uid() = user_id);
```

---

## Section 6 — SwiftData Model Definitions

### Rules

- All `@Model` classes live in `Data/Models/`.
- Never add `Codable` conformance to an `@Model` class — SwiftData's macro conflicts with `Codable` synthesis. Use DTO structs in `Data/DTOs/` for serialization.
- All SwiftUI previews must use an in-memory `ModelContainer`. Never use the live container in previews.
- Set up `VersionedSchema` from step 1 even if V1 has only one version. This prevents migration crashes on update.

### Model definitions

```swift
// Data/Models/RunnerProfileModel.swift
@Model final class RunnerProfileModel {
    var userID: String
    var ageRange: String
    var gender: String?
    var experienceLevel: String      // "beginner" | "intermediate" | "advanced"
    var weeklyMileage: Double
    var trainingFrequency: Int       // days per week
    var injuryHistory: String?
    var availableDays: [String]      // e.g. ["monday","wednesday","saturday"]
    var coachingStyle: String        // "minimal" | "supportive" | "performance"
    var onboardingCompleted: Bool
    var createdAt: Date

    @Relationship(deleteRule: .cascade) var goals: [GoalModel] = []
}

@Model final class GoalModel {
    var userID: String
    var raceType: String             // "5k" | "10k" | "half_marathon" | "marathon" | "custom"
    var goalType: String             // "finish" | "finish_time" | "pace_target" | "streak"
    var goalDate: Date
    var priorityLevel: String        // "conservative" | "balanced" | "aggressive"
    var feasibilityLabel: String?    // "green" | "yellow" | "red"
    var targetTimeSeconds: Int?
    var isActive: Bool
    var createdAt: Date

    @Relationship(deleteRule: .cascade) var plans: [TrainingPlanModel] = []
}

@Model final class TrainingPlanModel {
    var goalID: String
    var userID: String
    var generatedAt: Date
    var weeksTotal: Int
    var status: String               // "active" | "completed" | "archived"

    @Relationship(deleteRule: .cascade) var weeks: [TrainingWeekModel] = []
}

@Model final class TrainingWeekModel {
    var planID: String
    var userID: String
    var weekNumber: Int
    var focus: String                // "base" | "build" | "peak" | "taper" | "cutback"
    var plannedMileage: Double

    @Relationship(deleteRule: .cascade) var workouts: [WorkoutModel] = []
}

@Model final class WorkoutModel {
    var weekID: String
    var userID: String
    var dayOfWeek: Int               // 1=Monday … 7=Sunday
    var workoutType: String          // "easy" | "long" | "tempo" | "intervals" | "recovery" | "rest" | "cross_training" | "strength"
    var plannedDistance: Double?
    var plannedDurationSeconds: Int?
    var plannedPaceMin: Double?      // seconds per mile/km
    var plannedPaceMax: Double?
    var instructions: String
    var purpose: String
    var isEditedByUser: Bool         // protects workout from plan refresh overwrite
    var isCompleted: Bool
    var scheduledDate: Date

    @Relationship(deleteRule: .nullify) var completedRun: CompletedRunModel?
}

@Model final class CompletedRunModel {
    var userID: String
    var workoutID: String?           // nil for unplanned runs
    var startedAt: Date
    var endedAt: Date
    var actualDistanceMiles: Double
    var actualDurationSeconds: Int
    var avgPaceSecondsPerMile: Double
    var calories: Double?
    var routePolyline: String?       // Google Encoded Polyline format
    var splitsJSON: String?          // JSON array of Split DTOs
    var healthkitUUID: String?       // deduplication key
    var isSynced: Bool               // upload queue flag
}

@Model final class CoachingPreferencesModel {
    var userID: String
    var alertTooFast: Bool
    var alertTooSlow: Bool
    var alertSplits: Bool
    var alertIntervals: Bool
    var alertDistanceMarkers: Bool
    var alertHRZones: Bool
    var cueType: String              // "voice" | "haptic" | "visual" | "all"
    var coachingStyle: String
    var cueFrequencySeconds: Int     // minimum seconds between same-type cues
    var customRulesJSON: String?
    var updatedAt: Date
}

@Model final class PlanPreferencesModel {
    var userID: String
    var intensity: String            // "conservative" | "moderate" | "aggressive"
    var mileagePriority: String      // "mileage" | "speed" | "consistency" | "enjoyment"
    var autoAdjustOnMiss: Bool
    var preferredWeekdays: [String]
    var updatedAt: Date
}

@Model final class NotificationPreferencesModel {
    var userID: String
    var preRunReminderMinutes: Int   // minutes before scheduled workout; 0 = disabled
    var postRunPrompt: Bool
    var weeklyRecapDay: Int          // 1=Monday … 7=Sunday
    var achievementAlerts: Bool
    var updatedAt: Date
}

@Model final class AchievementModel {
    var userID: String
    var badgeType: String
    var earnedAt: Date
    var metadataJSON: String?
    var isSynced: Bool
}

@Model final class SyncQueueItemModel {
    var operationType: String        // "upsert" | "delete"
    var tableName: String
    var recordJSON: String           // serialized DTO
    var createdAt: Date
    var retryCount: Int
}
```

### VersionedSchema scaffold

```swift
// Data/Models/RacePrepSchema.swift
enum RacePrepSchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] = [
        RunnerProfileModel.self, GoalModel.self, TrainingPlanModel.self,
        TrainingWeekModel.self, WorkoutModel.self, CompletedRunModel.self,
        CoachingPreferencesModel.self, PlanPreferencesModel.self,
        NotificationPreferencesModel.self, AchievementModel.self,
        SyncQueueItemModel.self
    ]
}

enum RacePrepMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] = [RacePrepSchemaV1.self]
    static var stages: [MigrationStage] = []   // add stages here for future versions
}
```

### ModelContainer setup

```swift
// App/RacePrepApp.swift
@main struct RacePrepApp: App {
    let container: ModelContainer = {
        let schema = Schema(RacePrepSchemaV1.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        return try! ModelContainer(for: schema, migrationPlan: RacePrepMigrationPlan.self, configurations: [config])
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .modelContainer(container)
        }
    }
}
```

**[TRAP]** The `ModelContainer` must be created once here and nowhere else. Any service that needs a `ModelContext` must receive one via `@Environment(\.modelContext)` or as an injected parameter — never by creating a new container.

---

## Section 7 — Auth Implementation

### SupabaseClientProvider

```swift
// Data/Sync/SupabaseClientProvider.swift
import Supabase

final class SupabaseClientProvider {
    static let shared = SupabaseClientProvider()
    let client: SupabaseClient

    private init() {
        client = SupabaseClient(
            supabaseURL: AppConfig.supabaseURL,
            supabaseKey: AppConfig.supabaseAnonKey
        )
    }
}
```

Use `SupabaseClientProvider.shared.client` everywhere. Never instantiate `SupabaseClient` more than once.

### AuthViewModel

```swift
// Presentation/Auth/AuthViewModel.swift
@MainActor final class AuthViewModel: ObservableObject {
    @Published var session: Session?
    @Published var isLoading = false
    @Published var error: String?

    private let supabase = SupabaseClientProvider.shared.client

    init() {
        Task { await listenToAuthChanges() }
    }

    func listenToAuthChanges() async {
        for await (event, session) in supabase.auth.authStateChanges {
            self.session = session
        }
    }

    func signInWithEmail(email: String, password: String) async { ... }
    func signUpWithEmail(email: String, password: String) async { ... }
    func signInWithGoogle() async { ... }
    func signOut() async { ... }
}
```

### Google Sign-In [TRAP]

**The `openURL` handler must be on the `WindowGroup` scene, not on `AppDelegate`.** Failure to do this causes a silent hang where the Google OAuth sheet dismisses but no callback fires.

```swift
// App/RacePrepApp.swift — inside WindowGroup
.onOpenURL { url in
    GIDSignIn.sharedInstance.handle(url)
}
```

Google Sign-In flow in `AuthViewModel`:

```swift
func signInWithGoogle() async {
    guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
          let rootVC = windowScene.windows.first?.rootViewController else { return }

    do {
        let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: rootVC)
        guard let idToken = result.user.idToken?.tokenString else { return }
        try await supabase.auth.signInWithIdToken(
            credentials: .init(provider: .google, idToken: idToken)
        )
    } catch {
        self.error = error.localizedDescription
    }
}
```

Add the Google reverse client ID URL scheme to `Info.plist`:

```xml
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleURLSchemes</key>
    <array>
      <string>$(GOOGLE_REVERSED_CLIENT_ID)</string>
    </array>
  </dict>
</array>
```

Add `GOOGLE_REVERSED_CLIENT_ID` to `.xcconfig` (it is the reverse of the client ID: `com.googleusercontent.apps.your-client-id`).

### Root navigation

```swift
// App/RootView.swift
struct RootView: View {
    @EnvironmentObject var auth: AuthViewModel

    var body: some View {
        if auth.session != nil {
            MainTabView()
        } else {
            AuthView()
        }
    }
}
```

---

## Section 8 — Onboarding Flow

### Screen sequence

1. `WelcomeView` — app pitch, "Get Started" button
2. `PermissionsView` — explains each permission before the system prompt fires, in order:
   a. HealthKit (non-blocking — denied is acceptable, app degrades gracefully)
   b. Location (request `WhenInUse` during onboarding; upgrade to `Always` before first run)
   c. Notifications
3. `ProfileSetupView` — multi-step form:
   - Age range (picker)
   - Gender (optional picker)
   - Experience level (segmented: Beginner / Intermediate / Advanced)
   - Current weekly mileage (numeric)
   - Training days per week (stepper)
   - Available days (multi-select weekday picker)
   - Injury history / constraints (free text, optional)
   - Preferred coaching style (segmented: Minimal / Supportive / Performance-Focused)
4. On submit: write `RunnerProfileModel` to SwiftData, sync to Supabase, navigate to Goal Setup.

### Onboarding gate

Check for onboarding completion on app launch:

```swift
// after auth, before showing MainTabView
if runnerProfile == nil || !runnerProfile.onboardingCompleted {
    OnboardingView()
} else {
    MainTabView()
}
```

**[TRAP]** HealthKit authorization result must be awaited before proceeding, but a `denied` result is not an error — do not block onboarding on HealthKit approval. Set a flag `healthkitAuthorized: Bool` on the profile and handle degraded mode throughout the app.

---

## Section 9 — Goal Setup and Feasibility Engine

### Goal creation form fields

- Race type: 5K / 10K / Half Marathon / Marathon / Custom Distance
- Goal type: Just Finish / Finish Time / Pace Target / Completion Streak
- Goal date (date picker, minimum 4 weeks from today)
- Priority level: Conservative / Balanced / Aggressive

### Edge Function: `evaluate-feasibility`

**Request body:**
```typescript
{
  runner_profile: {
    experience_level: "beginner" | "intermediate" | "advanced",
    weekly_mileage: number,
    training_frequency: number,
    recent_race_results: Array<{ distance: string, time_seconds: number }> // optional
  },
  goal: {
    race_type: string,
    goal_type: string,
    target_time_seconds: number | null,
    goal_date: string,              // ISO 8601
    priority_level: string
  }
}
```

**Response body:**
```typescript
{
  feasibility_label: "green" | "yellow" | "red",
  explanation_text: string,         // generated by Claude Haiku
  weeks_available: number,
  weeks_recommended_minimum: number,
  vdot_estimate: number | null,
  predicted_finish_seconds: number | null,
  gap_seconds: number | null,       // target - predicted; negative = goal is too fast
  risk_factors: string[],
  suggested_alternatives: Array<{
    race_type: string,
    target_time_seconds: number,
    goal_date: string,
    label: string                   // human-readable description
  }>
}
```

### Feasibility algorithm (deterministic — no AI)

```typescript
// Supabase/functions/evaluate-feasibility/index.ts

const MINIMUM_WEEKS: Record<string, number> = {
  "5k": 8, "10k": 10, "half_marathon": 14, "marathon": 18
};

// 1. Compute VDOT from best recent race result (Jack Daniels formula)
// 2. Predict finish time for target race from VDOT
// 3. Compare to target time
// 4. Check weeks_available >= minimum for race type
// 5. Check weekly mileage does not require >10% per week increase to reach target
// 6. Label: green if gap < 5%, yellow if gap 5-20%, red if gap > 20% or weeks insufficient
// 7. Call Claude Haiku ONLY to write explanation_text from the deterministic result
```

Claude Haiku system prompt (for explanation_text only):
```
You are a supportive running coach. Given a feasibility assessment result, write a 2-3 sentence explanation in plain English that is honest but encouraging. Do not make up numbers. Only use the data provided. Return only the explanation string, no JSON wrapper.
```

### Feasibility result screen

- Green/yellow: show label + explanation + "Generate My Plan" button
- Red: show label + explanation + risk factors list + suggested alternatives carousel. User must either select an alternative or explicitly tap "Proceed Anyway" before plan generation.

---

## Section 10 — Training Plan Generator

### Edge Function: `generate-training-plan`

**Request body:**
```typescript
{
  goal_id: string,
  runner_profile: RunnerProfileSnapshot,
  plan_preferences: PlanPreferencesSnapshot
}
```

**Response body:**
```typescript
{
  plan: {
    weeks_total: number,
    weeks: Array<{
      week_number: number,
      focus: "base" | "build" | "peak" | "taper" | "cutback",
      planned_mileage: number,
      workouts: Array<{
        day_of_week: number,        // 1=Mon, 7=Sun
        workout_type: string,
        planned_distance: number | null,
        planned_duration_seconds: number | null,
        planned_pace_min: number | null,
        planned_pace_max: number | null,
        instructions: string,
        purpose: string
      }>
    }>
  }
}
```

### Plan generation algorithm

```typescript
// Phase structure by race type and weeks available:
// Marathon (18+ weeks): weeks 1-8 base, 9-14 build, 15-16 peak, 17-18 taper
// Half Marathon (14+ weeks): weeks 1-6 base, 7-11 build, 12-13 peak, 14 taper
// 10K (10+ weeks): weeks 1-4 base, 5-8 build, 9 peak, 10 taper
// 5K (8+ weeks): weeks 1-3 base, 4-6 build, 7 peak, 8 taper

// Cutback week: every 4th week reduce mileage by 20%

// Workout distribution by experience level per week:
// Beginner: 80% easy, 20% long run, no intervals until week 5+
// Intermediate: 60% easy, 20% long run, 10% tempo, 10% intervals
// Advanced: 50% easy, 20% long run, 15% tempo, 15% intervals

// Constraints:
// - Never schedule tempo + intervals on consecutive days
// - Long run on weekend (Saturday or Sunday, user-preferred day)
// - Easy run day after any hard effort
// - Do not schedule runs on unavailable days
// - Never increase long run by more than 2 miles week-over-week
// - Marathon long run cap: 22 miles
// - Scale paces from VDOT estimate
```

### `is_edited_by_user` protection

When refreshing a plan, the iOS client must:
1. Fetch the new plan JSON from the Edge Function.
2. For each future workout in the new plan, check if a local workout on the same date has `isEditedByUser = true`.
3. If yes: skip that workout in the new plan (preserve the user's version).
4. If no: soft-delete the old future workout and insert the new one.
5. Never touch completed workouts.

---

## Section 11 — Run Tracking

### GPSTrackingService

```swift
// Data/GPS/GPSTrackingService.swift
protocol GPSTracking {
    func start()
    func pause()
    func resume()
    func stop() -> [CLLocation]
}

final class GPSTrackingService: NSObject, GPSTracking, CLLocationManagerDelegate {
    private let locationManager = CLLocationManager()
    private var locationBuffer: [CLLocation] = []

    func configure() {
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        locationManager.distanceFilter = 5          // meters
        locationManager.pausesLocationUpdatesAutomatically = false  // [TRAP]
        locationManager.allowsBackgroundLocationUpdates = true      // [TRAP]
        locationManager.activityType = .fitness
    }
}
```

**[TRAP]** Both `pausesLocationUpdatesAutomatically = false` and `allowsBackgroundLocationUpdates = true` are required or iOS will suspend location updates mid-run. Also add `"App registers for location updates in the background"` to `UIBackgroundModes` in `Info.plist`.

### RunTrackingViewModel state machine

States: `.idle` → `.waitingForGPS` → `.active` ⇄ `.paused` → `.ended`

Transitions:
- User taps Start: `.idle` → `.waitingForGPS`
- First GPS fix received: `.waitingForGPS` → `.active`
- User taps Pause: `.active` → `.paused`
- User taps Resume: `.paused` → `.active`
- User taps End: `.active` or `.paused` → `.ended`

On `.ended`:
1. Stop `GPSTrackingService`, collect location buffer
2. Encode route to Google Encoded Polyline (use `PolylineEncoder` from `RacePrepShared`)
3. Compute `avgPaceSecondsPerMile` from total distance and elapsed moving time
4. Write `CompletedRunModel` to SwiftData
5. Call `HealthKitAdapter.writeWorkout(completedRun:)`
6. End Live Activity
7. Mark associated `WorkoutModel.isCompleted = true` (if planned run)
8. Enqueue sync operation
9. Navigate to post-run summary

### Structured workout segment sequencer

For planned workouts with intervals, track the current segment:

```swift
enum WorkoutSegment {
    case warmup(targetDistance: Double)
    case interval(index: Int, targetDistance: Double, targetPace: Double)
    case recovery(index: Int, targetDuration: TimeInterval)
    case cooldown(targetDistance: Double)
}
```

Advance to the next segment when the current segment's distance or time target is met. Trigger `IntervalTransition` coaching cue on each transition.

### Route encoding [DECISION #4]

**Use Google Encoded Polyline format.** Rationale: compact string representation reduces SwiftData storage and upload bandwidth. Precision: 5 decimal places (≈1m accuracy). The `PolylineEncoder` in `RacePrepShared` implements this.

---

## Section 12 — Live Coaching Engine

### Protocol

```swift
// Domain/CoachingRulesEngine/CoachingRulesEngine.swift
protocol CoachingRulesEngineProtocol {
    func evaluate(update: RunUpdate, policy: CoachingPolicy) -> [CoachingCue]
}

struct RunUpdate {
    let currentPaceSecondsPerMile: Double
    let targetPaceSecondsPerMile: Double
    let targetPaceToleranceSecs: Double      // default ±15 secs
    let distanceMiles: Double
    let elapsedSeconds: TimeInterval
    let heartRateBPM: Double?
    let currentSegment: WorkoutSegment?
    let heartRateZone: HeartRateZone?
}

enum CoachingCue {
    case paceTooFast(secondsOver: Double)
    case paceTooSlow(secondsUnder: Double)
    case splitComplete(splitNumber: Int, splitPace: Double)
    case intervalTransition(nextSegment: WorkoutSegment)
    case distanceMarker(miles: Double)
    case heartRateZoneChange(zone: HeartRateZone)
    case safetyCritical(message: String)     // bypasses rate limiter
}
```

### Rate limiter

```swift
// Domain/CoachingRulesEngine/CueRateLimiter.swift
final class CueRateLimiter {
    private var lastCueTime: [String: Date] = [:]

    func shouldDeliver(cue: CoachingCue, minimumIntervalSeconds: Int) -> Bool {
        let key = cue.typeKey
        if case .safetyCritical = cue { return true }  // always deliver
        guard let last = lastCueTime[key] else {
            lastCueTime[key] = Date()
            return true
        }
        if Date().timeIntervalSince(last) >= Double(minimumIntervalSeconds) {
            lastCueTime[key] = Date()
            return true
        }
        return false
    }
}
```

### AVFoundation audio session [TRAP]

Configure the audio session before the first speech synthesis call — or coaching cues will pause the user's music:

```swift
// Data/GPS/AudioSessionConfigurator.swift
func configureForRunCoaching() {
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback, options: [.mixWithOthers, .duckOthers])
    try? session.setActive(true)
}
```

Handle interruptions (phone calls):

```swift
NotificationCenter.default.addObserver(
    forName: AVAudioSession.interruptionNotification,
    object: nil,
    queue: .main
) { notification in
    // pause coaching; resume when interruptionType == .ended
}
```

### Heart rate zone computation

```swift
enum HeartRateZone: Int, CaseIterable {
    case zone1 = 1  // recovery: < 60% max HR
    case zone2 = 2  // aerobic: 60-70%
    case zone3 = 3  // tempo: 70-80%
    case zone4 = 4  // threshold: 80-90%
    case zone5 = 5  // VO2max: > 90%
}

// Max HR estimate from age range midpoint (Tanaka formula: 208 - 0.7 * age)
func maxHeartRate(ageRange: String) -> Double { ... }
```

---

## Section 13 — Customization System

### Preference models

All four models are defined in `Customization/Preferences/`. They mirror the SwiftData models and have corresponding DTO structs for API serialization.

### PolicyEvaluator

```swift
// Customization/PolicyEvaluator/PolicyEvaluator.swift
struct CoachingPolicy {
    let alertTooFast: Bool
    let alertTooSlow: Bool
    let alertSplits: Bool
    let alertIntervals: Bool
    let alertDistanceMarkers: Bool
    let alertHRZones: Bool
    let cueType: CueType
    let coachingStyle: CoachingStyle
    let minimumCueIntervalSeconds: Int
}

final class PolicyEvaluator {
    func evaluate(preferences: CoachingPreferencesModel) -> CoachingPolicy {
        CoachingPolicy(
            alertTooFast: preferences.alertTooFast,
            alertTooSlow: preferences.alertTooSlow,
            // ... map all fields
        )
    }
}
```

### NLPParserClient

```swift
// Data/NLP/NLPParserClient.swift
protocol NLPParserClientProtocol {
    func parsePreferenceUpdate(_ text: String, current: CoachingPreferencesDTO) async throws -> PreferencePatchDTO
}
```

### Edge Function: `parse-nlp-preferences`

**Request body:**
```typescript
{
  user_input: string,
  current_preferences: CoachingPreferencesDTO
}
```

Claude Haiku system prompt:
```
You are a running coach assistant that translates natural-language coaching preferences into structured settings.

Given the user's instruction and their current preferences, return ONLY a JSON object (a "PreferencePatch") containing the fields that should change. Do not include fields that should remain unchanged. Do not include any explanation text — return only the JSON object.

The PreferencePatch schema:
{
  "alert_too_fast": boolean,        // optional
  "alert_too_slow": boolean,        // optional
  "alert_splits": boolean,          // optional
  "alert_intervals": boolean,       // optional
  "alert_distance_markers": boolean,// optional
  "cue_type": "voice"|"haptic"|"visual"|"all", // optional
  "coaching_style": "minimal"|"supportive"|"performance", // optional
  "cue_frequency_seconds": number   // optional
}

If the instruction is ambiguous or cannot be mapped to this schema, return an empty object {}.
```

**Response body:**
```typescript
{ patch: PreferencePatchDTO }
```

### iOS validation before applying patch

```swift
// validate the patch before applying
guard let patch = try? JSONDecoder().decode(PreferencePatchDTO.self, from: patchData) else {
    // show "Couldn't understand that, try rephrasing"
    return
}
// show confirmation diff screen
// user confirms → apply patch to CoachingPreferencesModel
// enqueue sync
```

### Confirmation diff screen

Show the user exactly what will change before applying:
```
These settings will change:
• Pace-too-fast alerts: On → Off
Confirm  Cancel
```

---

## Section 14 — HealthKit Integration

### HealthKitAdapter

```swift
// Data/HealthKit/HealthKitAdapter.swift
protocol HealthKitAdapterProtocol {
    func requestAuthorization() async -> Bool
    func writeWorkout(_ run: CompletedRunModel) async throws
    func readRecentWorkouts(since date: Date) async throws -> [HKWorkout]
    func streamHeartRate(handler: @escaping (Double) -> Void) -> HKQuery
    func readCaloriesBurned(for workout: HKWorkout) async throws -> Double
}
```

### Authorization types

```swift
let readTypes: Set<HKObjectType> = [
    HKObjectType.workoutType(),
    HKObjectType.quantityType(forIdentifier: .heartRate)!,
    HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
    HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning)!,
    HKObjectType.quantityType(forIdentifier: .stepCount)!
]

let writeTypes: Set<HKSampleType> = [
    HKObjectType.workoutType(),
    HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
    HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning)!
]
```

**[TRAP]** HealthKit authorization is per-type, not all-or-nothing. Check each type's authorization status before read/write. Do not assume that requesting authorization means it was granted.

### Deduplication

Before importing a HealthKit workout as a `CompletedRunModel`:
```swift
// check if healthkit_uuid already exists
let existing = try? modelContext.fetch(
    FetchDescriptor<CompletedRunModel>(
        predicate: #Predicate { $0.healthkitUUID == hkWorkout.uuid.uuidString }
    )
)
guard existing?.isEmpty ?? true else { return }  // skip duplicate
```

### Graceful degradation

When HealthKit is denied:
- Do not crash or block any flow
- Hide heart-rate-dependent coaching triggers (HR zone cue)
- Hide calorie display in stats
- Show a banner: "Enable Health access in Settings to track heart rate and calories"

---

## Section 15 — Stats and Progress Dashboard

### StatsViewModel

```swift
// Presentation/Stats/StatsViewModel.swift
@MainActor final class StatsViewModel: ObservableObject {
    @Published var weeklyMileage: Double = 0
    @Published var currentStreak: Int = 0
    @Published var completionRate: Double = 0
    @Published var paceTrendSecondsPerMilePerWeek: Double = 0
    @Published var personalRecords: [String: Double] = [:]  // distance → best pace

    func load(runs: [CompletedRunModel], workouts: [WorkoutModel]) {
        weeklyMileage = computeWeeklyMileage(runs)
        currentStreak = computeStreak(runs)
        completionRate = computeCompletionRate(runs, workouts)
        paceTrendSecondsPerMilePerWeek = computePaceTrend(runs)
        personalRecords = computePersonalRecords(runs)
    }
}
```

### Streak rules

- A day counts toward streak if it has at least one `CompletedRunModel` with `endedAt` on that calendar day.
- A day with a `WorkoutModel` of type `rest` or `cross_training` does not break the streak even without a run.
- A day with a missed run workout (not rest) breaks the streak.

### Swift Charts

Use `import Charts` (iOS 16+). Implement:
- Weekly volume bar chart (last 12 weeks)
- Pace trend line chart (last 20 runs, with linear regression overlay)
- Plan adherence bar chart (completed vs scheduled per week)
- Time in zones pie/donut chart (from completed runs with HR data)

---

## Section 16 — Notifications, Achievements, Motivation

### NotificationScheduler

```swift
// Support/NotificationScheduler.swift
final class NotificationScheduler {
    func schedulePreRunReminder(for workout: WorkoutModel, minutesBefore: Int) { ... }
    func schedulePostRunPrompt(after run: CompletedRunModel) { ... }
    func scheduleWeeklyRecap(dayOfWeek: Int) { ... }
    func scheduleAchievementAlert(badge: AchievementModel) { ... }
}
```

### Achievement engine

```swift
// Domain/AchievementEngine/AchievementEngine.swift
final class AchievementEngine {
    func evaluate(runs: [CompletedRunModel], achievements: [AchievementModel]) -> [AchievementModel] {
        // returns only NEW achievements not already in achievements array
        // idempotent: checking again never re-awards the same badge
    }
}
```

Badge types for V1: `first_run`, `five_streak`, `ten_streak`, `first_long_run`, `plan_week_complete`, `first_5k`, `first_10k`, `first_half_marathon`, `first_marathon`, `all_easy_runs_week`.

### Background push for weekly recap

**[TRAP]** Do not rely solely on `BGAppRefreshTask` for weekly recap — iOS does not guarantee execution. Configure a Supabase scheduled Edge Function (via pg_cron or a cron trigger) to send a push notification with `content-available: 1` at the user's preferred recap time. The app handles this silent push by fetching and displaying the recap.

Edge Function: `generate-recap`
- Fetch the user's week stats from Postgres
- Optionally call Claude Sonnet 4.6 to generate motivational recap text
- Send push via Supabase's push notification API

---

## Section 17 — Supabase Sync Service

### SupabaseSyncService

```swift
// Data/Sync/SupabaseSyncService.swift
protocol SupabaseSyncServiceProtocol {
    func syncRunnerProfile(_ profile: RunnerProfileModel) async
    func syncCompletedRun(_ run: CompletedRunModel) async
    func syncPreferences(_ prefs: CoachingPreferencesModel) async
    func processOfflineQueue(context: ModelContext) async
    func subscribeToRealtimePlanUpdates(goalID: String, handler: @escaping (TrainingPlanDTO) -> Void)
}
```

### Conflict resolution rules [DECISION #5]

- **User-edited workouts** (`isEditedByUser = true`): local wins. Server plan refresh does not overwrite.
- **Plan content** (non-user-edited future workouts): server wins on plan refresh.
- **Preferences**: last-write-wins with `updatedAt` timestamp comparison.
- **Completed runs**: local wins (the phone recorded the run; server is just storage).

### Offline queue

Operations that fail due to network unavailability are stored as `SyncQueueItemModel` entries in SwiftData. On every app foreground event (`scenePhase == .active`), call `processOfflineQueue` to retry. Increment `retryCount` on failure. Abandon after 10 retries.

### Supabase Realtime

When a plan is server-regenerated (e.g., from `adapt-plan` Edge Function), the server inserts a new `training_plans` row. Subscribe to changes:

```swift
supabase.channel("plan-updates-\(goalID)")
    .on(.postgres, table: "training_plans", filter: "goal_id=eq.\(goalID)") { payload in
        // fetch and apply updated plan
    }
    .subscribe()
```

---

## Section 18 — App Intents, Widget, Live Activity

### StartRunIntent

```swift
// Support/AppIntents/StartRunIntent.swift
struct StartRunIntent: AppIntent {
    static var title: LocalizedStringResource = "Start Today's Run"

    func perform() async throws -> some IntentResult {
        // post a notification to the main app to navigate to run tracking
        return .result()
    }
}
```

Donate after each run start:
```swift
StartRunIntent.donate()
```

### Today widget

`RacePrepWidgetExtension` target. Displays today's planned workout: type, distance, time.

**[TRAP]** WidgetKit extensions cannot access the main app's SwiftData store directly. Use App Groups to share a lightweight `UserDefaults` entry containing today's workout summary, updated by the main app whenever the plan changes.

### Live Activity

```swift
struct RunActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var elapsedSeconds: Int
        var distanceMiles: Double
        var currentPaceSecondsPerMile: Double
        var targetPaceSecondsPerMile: Double
    }
}
```

- Start: `Activity<RunActivityAttributes>.request(attributes:contentState:pushType:)` on run begin
- Update: `activity.update(using: newContentState)` every 5 seconds during run
- End: `activity.end(using: finalState, dismissalPolicy: .after(Date().addingTimeInterval(300)))` on run completion

---

## Section 19 — Analytics and Crash Reporting

### AnalyticsService

```swift
// Support/Analytics/AnalyticsService.swift
protocol AnalyticsServiceProtocol {
    func track(_ event: AnalyticsEvent)
    func identify(userID: String)
}

enum AnalyticsEvent {
    case onboardingCompleted
    case goalCreated(raceType: String, feasibilityLabel: String)
    case planGenerated(weeksTotal: Int, raceType: String)
    case runStarted(isPlanned: Bool)
    case runCompleted(distanceMiles: Double, durationSeconds: Int)
    case coachingCueTriggered(cueType: String)
    case preferenceUpdatedNLP
    case preferenceUpdatedSettings(field: String)
    case achievementEarned(badgeType: String)
    case planAdapted(reason: String)
}
```

**Define `AnalyticsEvent` before writing any `track()` call.** Never use raw strings.

### Sentry

```swift
// App/RacePrepApp.swift — in init()
SentrySDK.start { options in
    options.dsn = AppConfig.sentryDSN
    options.environment = "production"  // or "development"
    options.sendDefaultPii = false       // [TRAP] — never send PII
    options.tracesSampleRate = 0.2
}
```

**[TRAP]** Never log GPS coordinates, user email, or names in Sentry breadcrumbs. Only log state transitions, event types, and anonymized counts.

---

## Section 20 — Acceptance Criteria (Self-Verification Checklist)

Before calling Gate 4 complete, verify all of the following as binary pass/fail:

### Auth
- [ ] Email sign-up creates a user in Supabase Auth and returns a valid session.
- [ ] Google Sign-In completes the OAuth flow and creates a Supabase session.
- [ ] Session persists across app cold restart (no re-login required).
- [ ] Sign-out clears session and navigates to auth screen.

### Onboarding
- [ ] New user completes onboarding and lands on Goal Setup.
- [ ] Existing user with completed profile skips onboarding and lands on Dashboard.
- [ ] HealthKit denial does not block onboarding or crash the app.

### Goal Setup and Feasibility
- [ ] A goal with current 5K time 35 min and sub-20 target in 8 weeks receives a red feasibility label.
- [ ] A red feasibility result shows the alternative suggestion screen before plan generation is accessible.
- [ ] A green feasibility result proceeds directly to plan generation.

### Training Plan
- [ ] A generated 18-week marathon plan contains base, build, peak, and taper phases.
- [ ] No two consecutive hard workout days (tempo + intervals) appear in any generated week.
- [ ] A workout with `isEditedByUser = true` is preserved unchanged after a plan refresh.
- [ ] A missed workout is not automatically scheduled the following day on plan refresh.

### Run Tracking
- [ ] The run tracking state machine transitions correctly through all states without crash.
- [ ] A completed run writes a `CompletedRunModel` with correct distance, duration, and pace.
- [ ] A completed run writes a corresponding `HKWorkout` to HealthKit.
- [ ] A completed run's route polyline decodes back to coordinates within 1m accuracy.

### Live Coaching
- [ ] `PaceTooFast` cue fires when current pace exceeds target by more than 10 sec/mile.
- [ ] `PaceTooSlow` cue fires when current pace is slower than target by more than 15 sec/mile.
- [ ] The same cue type does not fire more than once per 30 seconds.
- [ ] A `safetyCritical` cue fires immediately regardless of rate limiter state.
- [ ] With `alertTooFast = false` in preferences, `PaceTooFast` cue never fires.
- [ ] Coaching voice cues do not pause the user's background music.

### Customization / NLP
- [ ] NLP input "only tell me when I am too slow" results in `alertTooFast = false`, `alertTooSlow = true`.
- [ ] NLP input produces a confirmation diff screen before any preference is changed.
- [ ] NLP-updated preferences and settings-screen preferences share the same underlying model (changing one reflects in the other).
- [ ] An invalid or unrecognizable NLP input returns an empty patch and shows a "try rephrasing" message.

### Stats
- [ ] Weekly mileage aggregation is correct for runs that span a week boundary (Sunday night run included in the correct week).
- [ ] A one-day gap in running resets the streak to 0.
- [ ] A rest day in the plan does not break the streak.
- [ ] Completion rate computation excludes rest days from the denominator.

### HealthKit
- [ ] App does not crash when HealthKit authorization is denied.
- [ ] Importing the same HealthKit workout twice does not create duplicate `CompletedRunModel` entries.
- [ ] Heart-rate-dependent coaching features are hidden (not crashed) when HealthKit is denied.

### Sync / Offline
- [ ] A run completed in airplane mode appears in Supabase after network is restored.
- [ ] A server-originated plan refresh updates SwiftData without overwriting `isEditedByUser = true` workouts.

### Analytics / Crash
- [ ] `ANTHROPIC_API_KEY` does not appear anywhere in the compiled iOS app bundle.
- [ ] Sentry `sendDefaultPii` is set to `false` in production configuration.
- [ ] All canonical `AnalyticsEvent` cases are tracked at their respective trigger points.
