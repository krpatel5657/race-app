# Race Prep — Developer Guide

This guide gets a new engineer from zero to a running local environment. Follow sections in order on first setup.

---

## Section 1 — Prerequisites

Install everything below before cloning the repo.

| Tool | Version | Install |
|---|---|---|
| macOS | Sonoma (14) or later | System update |
| Xcode | 15.2 or later | Mac App Store |
| iOS Simulator | iOS 17.0 | Xcode → Platforms |
| Swift | 5.9 (bundled with Xcode 15) | via Xcode |
| Node.js | 18 or later | `brew install node` |
| Supabase CLI | latest | `brew install supabase/tap/supabase` |
| Deno | 1.40 or later | `brew install deno` |

Optional but recommended:

```bash
brew install swiftlint swiftformat xcbeautify
```

Verify your setup:

```bash
xcodebuild -version          # Xcode 15.2+
supabase --version           # 1.x
deno --version               # 1.40+
node --version               # v18+
```

---

## Section 2 — Repository Layout

```
race-app/
├── RacePrep/                      iOS app source
│   ├── App/                       Entry point, root view, container setup
│   ├── Presentation/              SwiftUI screens + ViewModels by feature
│   ├── Domain/                    Business logic engines (no UIKit/SwiftUI)
│   ├── Data/                      SwiftData models, HealthKit, GPS, sync, NLP
│   ├── Customization/             Preference models, PolicyEvaluator
│   ├── Support/                   Analytics, notifications, constants, extensions
│   └── Resources/                 Assets, Localizable.strings
├── RacePrepShared/                Local Swift package shared across app + extensions
│   └── Sources/RacePrepShared/    PolylineEncoder, PaceCalculator, WorkoutTypes
├── Supabase/
│   ├── config.toml                Local Supabase project config
│   ├── migrations/                Versioned SQL migration files
│   └── functions/                 Edge Functions (Deno/TypeScript)
│       ├── evaluate-feasibility/
│       ├── generate-training-plan/
│       ├── adapt-plan/
│       ├── parse-nlp-preferences/
│       └── generate-recap/
├── Tests/
│   ├── Unit/
│   ├── Integration/
│   └── UI/
├── Configuration/
│   ├── Dev.xcconfig.example       Committed template — copy to Dev.xcconfig
│   ├── Staging.xcconfig.example
│   └── Prod.xcconfig.example
├── AGENT_ENGINEERING_GUIDE.md
├── TEST_CASES.md
├── DATA_FLOW.md
└── DEVELOPMENT.md                 (this file)
```

---

## Section 3 — Local Environment Setup

### 1. Clone the repo

```bash
git clone https://github.com/your-org/race-app.git
cd race-app
```

### 2. Configure environment files

```bash
cp Configuration/Dev.xcconfig.example Configuration/Dev.xcconfig
```

Open `Configuration/Dev.xcconfig` and fill in all values:

```
SUPABASE_URL = http://localhost:54321
SUPABASE_ANON_KEY = <from supabase start output>
GOOGLE_CLIENT_ID = <from Google Cloud Console>
GOOGLE_REVERSED_CLIENT_ID = <reverse of GOOGLE_CLIENT_ID>
SENTRY_DSN = <from Sentry project settings>
POSTHOG_API_KEY = <from PostHog project settings>
POSTHOG_HOST = https://app.posthog.com
```

For local development, `SUPABASE_URL` is always `http://localhost:54321`.

### 3. Start local Supabase

```bash
cd Supabase
supabase start
```

On first run this pulls Docker images and takes a few minutes. On success you'll see:

```
API URL: http://localhost:54321
anon key: eyJ...
service_role key: eyJ...
Studio URL: http://localhost:54323
```

Copy the `anon key` into `SUPABASE_ANON_KEY` in `Dev.xcconfig`.

### 4. Apply database migrations

```bash
supabase db reset
```

This drops and recreates the local database, applying all migrations in `Supabase/migrations/` in order. Run this any time migrations change.

### 5. Set Edge Function secrets (local)

```bash
supabase secrets set ANTHROPIC_API_KEY=sk-ant-...
```

Verify:
```bash
supabase secrets list
```

### 6. Serve Edge Functions locally

```bash
supabase functions serve --env-file .env.local
```

Create `.env.local` (not committed):
```
ANTHROPIC_API_KEY=sk-ant-...
```

Edge Functions are now available at `http://localhost:54321/functions/v1/<name>`.

### 7. Open Xcode and run

```bash
open RacePrep.xcworkspace
```

- Select the `RacePrep` scheme
- Choose an iOS 17 simulator
- Press `Cmd+R`

The app should launch, connect to the local Supabase instance, and reach the auth screen.

---

## Section 4 — Environment Variables Reference

| Variable | Where it lives | Description | Source |
|---|---|---|---|
| `SUPABASE_URL` | iOS bundle (xcconfig) | Supabase project API URL | Supabase dashboard → Settings → API |
| `SUPABASE_ANON_KEY` | iOS bundle (xcconfig) | Supabase public anon key | Supabase dashboard → Settings → API |
| `GOOGLE_CLIENT_ID` | iOS bundle (xcconfig) | Google OAuth client ID for iOS | Google Cloud Console → Credentials |
| `GOOGLE_REVERSED_CLIENT_ID` | iOS bundle (xcconfig) | Reverse of client ID (URL scheme) | Same as above, reversed |
| `SENTRY_DSN` | iOS bundle (xcconfig) | Sentry error reporting endpoint | Sentry → Project → Settings → Client Keys |
| `POSTHOG_API_KEY` | iOS bundle (xcconfig) | PostHog analytics write key | PostHog → Project → Settings |
| `POSTHOG_HOST` | iOS bundle (xcconfig) | PostHog ingest host | `https://app.posthog.com` or self-hosted |
| `ANTHROPIC_API_KEY` | Edge Function secret ONLY | Claude API key | console.anthropic.com → API Keys |

**The `ANTHROPIC_API_KEY` must never appear in the iOS bundle.** It is set as a Supabase secret and accessed only inside Edge Functions via `Deno.env.get("ANTHROPIC_API_KEY")`.

---

## Section 5 — Running Edge Functions Locally

### Serve all functions

```bash
cd Supabase
supabase functions serve --env-file .env.local
```

### Test an individual function

```bash
# evaluate-feasibility
curl -X POST http://localhost:54321/functions/v1/evaluate-feasibility \
  -H "Authorization: Bearer <anon_key>" \
  -H "Content-Type: application/json" \
  -d '{
    "runner_profile": {
      "experience_level": "beginner",
      "weekly_mileage": 15,
      "training_frequency": 3
    },
    "goal": {
      "race_type": "5k",
      "goal_type": "finish_time",
      "target_time_seconds": 1800,
      "goal_date": "2025-10-01",
      "priority_level": "balanced"
    }
  }'
```

```bash
# parse-nlp-preferences
curl -X POST http://localhost:54321/functions/v1/parse-nlp-preferences \
  -H "Authorization: Bearer <anon_key>" \
  -H "Content-Type: application/json" \
  -d '{
    "user_input": "only tell me when I am too slow",
    "current_preferences": {
      "alert_too_fast": true,
      "alert_too_slow": true
    }
  }'
```

### View function logs

```bash
supabase functions logs evaluate-feasibility
```

---

## Section 6 — Running Tests

### Unit tests

In Xcode: `Cmd+U` or run all tests.

From the command line:
```bash
xcodebuild test \
  -scheme RacePrepTests \
  -destination "platform=iOS Simulator,name=iPhone 15,OS=17.0" \
  | xcbeautify
```

Unit tests run with mocked dependencies — no local Supabase required.

### Integration tests

Integration tests require the local Supabase instance to be running (`supabase start`).

```bash
xcodebuild test \
  -scheme RacePrepIntegrationTests \
  -destination "platform=iOS Simulator,name=iPhone 15,OS=17.0" \
  | xcbeautify
```

### UI tests

UI tests run against the iOS simulator. They require the Dev configuration pointing to local Supabase.

```bash
xcodebuild test \
  -scheme RacePrepUITests \
  -destination "platform=iOS Simulator,name=iPhone 15,OS=17.0" \
  | xcbeautify
```

### Test scheme breakdown

| Scheme | What it runs | Requires Supabase |
|---|---|---|
| `RacePrepTests` | Unit tests — all Domain, Customization, and Data logic | No |
| `RacePrepIntegrationTests` | Integration tests — Supabase sync, HealthKit mock, Edge Function calls | Yes (local) |
| `RacePrepUITests` | End-to-end UI flows on simulator | Yes (local) |

---

## Section 7 — Branching Strategy

### Rules

- `main` is always deployable to TestFlight. Never commit broken code to `main`.
- All work happens on feature or fix branches.
- Direct commits to `main` are not allowed — use pull requests.
- Every PR must have a passing CI build (Xcode Cloud) before merge.
- Merge strategy: **squash merge** to keep history clean.

### Branch naming

```
feature/<ticket-id>-short-description
fix/<ticket-id>-short-description
chore/<short-description>
```

Examples:
```
feature/RP-12-google-sign-in
fix/RP-47-pace-calculation-boundary
chore/update-supabase-sdk
```

### Commit messages

Use imperative, present tense. Reference step numbers from `AGENT_ENGINEERING_GUIDE.md` when implementing spec steps:

```
Add GPSTrackingService with background location support (step 26)
Fix coaching rate limiter not resetting on run restart
Update supabase-swift to 2.1.0
```

---

## Section 8 — Code Style

### Linting and formatting

SwiftLint and SwiftFormat run as build phases. Fix all warnings before submitting a PR. Do not disable rules inline unless absolutely necessary (document why).

```bash
# run manually
swiftlint lint --strict
swiftformat .
```

### File and type naming

| Thing | Convention | Example |
|---|---|---|
| SwiftUI views | `<Screen>View.swift` | `GoalSetupView.swift` |
| ViewModels | `<Screen>ViewModel.swift` | `GoalSetupViewModel.swift` |
| Protocols | Named as capability, no `Protocol` suffix | `GPSTracking`, not `GPSTrackingProtocol` |
| SwiftData models | `<Entity>Model.swift` | `WorkoutModel.swift` |
| DTO structs | `<Entity>DTO.swift` | `WorkoutDTO.swift` |
| Edge Functions | `index.ts` inside named folder | `functions/evaluate-feasibility/index.ts` |

### MARK sections

Every file with more than ~50 lines should use `// MARK:` to organize sections:

```swift
// MARK: - Properties
// MARK: - Lifecycle
// MARK: - Public Interface
// MARK: - Private Helpers
```

### Import ordering

1. System frameworks (`Foundation`, `SwiftUI`, `HealthKit`)
2. Third-party packages (`Supabase`, `GoogleSignIn`, `Sentry`)
3. Local modules (`RacePrepShared`)

Separate groups with a blank line.

### Business logic placement

**No business logic in SwiftUI `body`.** Views declare layout and bind to ViewModels. All logic goes in ViewModels (for presentation logic) or Domain services (for business logic).

```swift
// Wrong
var body: some View {
    let pace = run.distance > 0 ? run.duration / run.distance : 0  // ❌
    Text(formatPace(pace))
}

// Right — computed in ViewModel
var body: some View {
    Text(viewModel.formattedAveragePace)  // ✅
}
```

### SwiftData context access

Access `ModelContext` only via `@Environment(\.modelContext)` in views or through injected context in services. Never create a new `ModelContainer` outside of `RacePrepApp.swift`.

---

## Section 9 — Supabase Migration Workflow

### Creating a new migration

```bash
cd Supabase
supabase migration new <descriptive_name>
# creates: migrations/YYYYMMDDHHMMSS_descriptive_name.sql
```

Write your SQL in the generated file.

### Applying locally

```bash
supabase db reset
# drops and recreates local DB, applies all migrations
```

Or apply only new migrations (without reset):
```bash
supabase db push --local
```

### Applying to staging / production

```bash
# staging
supabase db push --project-ref <staging-project-ref>

# production
supabase db push --project-ref <prod-project-ref>
```

Always apply to staging and verify before applying to production.

### Migration conventions

- **Additive only** — do not drop columns or tables in a migration without a preceding deploy window. Add new columns as nullable, then backfill, then make NOT NULL in a separate migration.
- **Name migrations clearly** — `add_is_edited_by_user_to_workouts`, not `update_table`.
- **Include rollback comments** — for each migration, add a comment block with the manual rollback SQL.
- **Test RLS** — after any schema change, verify RLS policies still work for user-owned tables.

---

## Section 10 — Release Process

### Build pipeline (Xcode Cloud)

Two workflows are configured in Xcode Cloud:

| Workflow | Trigger | Action |
|---|---|---|
| `PR Check` | Pull request opened/updated | Build + run all tests |
| `TestFlight Deploy` | Merge to `main` | Build + test + upload to TestFlight (Internal group) |

### Promoting to external TestFlight / App Store

1. In App Store Connect, find the build in TestFlight.
2. Add to external group for broader beta testing.
3. For App Store release: submit for review from App Store Connect.

### Deploying Edge Functions

```bash
# deploy a single function to production
supabase functions deploy evaluate-feasibility --project-ref <prod-ref>

# deploy all functions
supabase functions deploy --project-ref <prod-ref>
```

### Managing secrets on staging/production

```bash
supabase secrets set ANTHROPIC_API_KEY=sk-ant-... --project-ref <ref>
supabase secrets list --project-ref <ref>
```

Never store secrets in source control. The `.env.local` file is in `.gitignore`.

### Version numbering

- **Marketing version** (`CFBundleShortVersionString`): `MAJOR.MINOR.PATCH` — bump manually for each release.
- **Build number** (`CFBundleVersion`): auto-incremented by Xcode Cloud on each build.
