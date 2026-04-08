# Race Prep — Data Flow Diagrams

This document describes the five critical data flows in the Race Prep app. Each flow includes a Mermaid sequence diagram (happy path), actor responsibilities, failure modes, and implementation notes. Read this document before writing any code for the flows described — the sequencing decisions here resolve known implementation traps.

---

## Flow 1 — Auth and Onboarding

### Purpose

Covers two paths: a returning user restoring their session, and a new user completing signup and onboarding. This is the most common source of subtle bugs: Google Sign-In's URL handling must be scene-level, and HealthKit authorization must be non-blocking.

```mermaid
sequenceDiagram
    participant U as User
    participant App as iOS App
    participant Keychain
    participant Google as Google OAuth
    participant Supa as Supabase Auth
    participant DB as Supabase Postgres
    participant HK as HealthKit
    participant Loc as Core Location
    participant Notif as UserNotifications

    App->>Keychain: Restore session on launch
    alt Session found
        Keychain-->>App: Valid JWT
        App->>DB: Check runner_profiles for user_id
        alt Profile exists and onboardingCompleted = true
            DB-->>App: Profile row
            App->>App: Navigate to MainTabView
        else No profile or onboarding incomplete
            App->>App: Navigate to OnboardingView
        end
    else No session
        App->>App: Navigate to AuthView
        U->>App: Tap "Sign in with Google"
        App->>Google: GIDSignIn.signIn(withPresenting:)
        Google-->>U: Show Google OAuth sheet
        U->>Google: Approve access
        Google-->>App: Identity token (via openURL on scene)
        App->>Supa: signInWithIdToken(provider: .google, idToken:)
        Supa->>Google: Verify token
        Google-->>Supa: Token valid
        Supa-->>App: JWT + Session
        App->>Keychain: Store session
        App->>App: Navigate to OnboardingView
    end

    Note over App,Notif: Onboarding — permissions sequence
    App->>HK: requestAuthorization(toShare:read:)
    HK-->>U: System permission sheet
    U-->>HK: Approve or Deny (both are acceptable)
    HK-->>App: Authorization result (non-blocking)
    App->>Loc: requestWhenInUseAuthorization()
    Loc-->>U: System permission sheet
    U-->>Loc: Approve
    Loc-->>App: Authorization result
    App->>Notif: requestAuthorization(options:)
    Notif-->>U: System permission sheet
    U-->>Notif: Approve or Deny
    Notif-->>App: Authorization result

    Note over App,DB: Profile setup
    U->>App: Submit profile form
    App->>App: Write RunnerProfileModel to SwiftData
    App->>DB: Upsert runner_profiles row
    DB-->>App: Success
    App->>App: Navigate to GoalSetupView
```

### Actor responsibilities

| Actor | Responsibility |
|---|---|
| iOS App | Session restoration, routing, form validation, SwiftData write |
| Keychain | Supabase SDK manages this automatically — do not override |
| Google OAuth | Identity provider; returns `idToken` |
| Supabase Auth | Verifies Google identity token; creates or finds user; issues JWT |
| Supabase Postgres | Stores `runner_profiles`; checked to determine onboarding state |
| HealthKit | System-managed authorization — result may be denied; app must not block on this |
| Core Location | Required for run tracking; request during onboarding |
| UserNotifications | Optional; denial degrades notification features only |

### Failure modes

| Failure | Behavior |
|---|---|
| `openURL` not wired to scene | Google OAuth sheet dismisses silently; no callback fires; user appears stuck. Fix: `onOpenURL` on `WindowGroup`, not on `AppDelegate`. |
| Supabase JWT expires | `AuthChangeEvent.signedOut` fires; SDK auto-refreshes silently in most cases; if refresh fails, navigate to `AuthView`. |
| HealthKit denied | Set `healthkitAuthorized = false` on profile; hide HR-dependent features; show "Enable in Settings" banner. Never crash or block. |
| DB write fails on profile save | Enqueue as `SyncQueueItemModel`; retry on next foreground event. Proceed with onboarding using local SwiftData copy. |

---

## Flow 2 — Training Plan Generation

### Purpose

Covers goal submission through plan display. The key architectural pattern here is **deterministic-rules-first, AI-explanation-second**: feasibility is computed by rules, not by Claude. Claude Haiku only writes the human-readable explanation string. This ensures explainability and testability.

```mermaid
sequenceDiagram
    participant U as User
    participant App as iOS App
    participant SD as SwiftData
    participant EF as Edge Fn: evaluate-feasibility
    participant Haiku as Claude Haiku
    participant GTP as Edge Fn: generate-training-plan
    participant DB as Supabase Postgres

    U->>App: Submit GoalSetupForm
    App->>App: Show loading state
    App->>EF: POST evaluate-feasibility {runner_profile, goal}

    Note over EF: Deterministic VDOT rules
    EF->>EF: Compute VDOT from recent race results
    EF->>EF: Predict finish time for target race
    EF->>EF: Evaluate gap, weeks available, mileage ramp
    EF->>EF: Assign feasibility_label (green/yellow/red)
    EF->>EF: Compute suggested_alternatives
    EF->>Haiku: Generate explanation_text from deterministic result
    Haiku-->>EF: explanation_text string
    EF-->>App: {feasibility_label, explanation_text, alternatives, risk_factors}

    alt feasibility_label = "red"
        App->>U: Show FeasibilityAlternativesView
        alt User selects alternative
            U->>App: Tap alternative goal
            App->>App: Update goal form values
        else User proceeds anyway
            U->>App: Tap "Proceed Anyway"
        end
    else feasibility_label = "green" or "yellow"
        App->>U: Show feasibility result with explanation
    end

    U->>App: Tap "Generate My Plan"
    App->>App: Show plan loading state (up to 30s timeout)
    App->>GTP: POST generate-training-plan {goal_id, runner_profile_snapshot, plan_preferences_snapshot}

    Note over GTP: Deterministic algorithm
    GTP->>GTP: Compute phase structure (base/build/peak/taper)
    GTP->>GTP: Distribute workout types by experience level
    GTP->>GTP: Apply cutback week cadence (every 4th week)
    GTP->>GTP: Enforce no-consecutive-hard-days constraint
    GTP->>GTP: Scale paces from VDOT estimate
    GTP->>DB: INSERT training_plans, training_weeks, workouts
    DB-->>GTP: Inserted IDs
    GTP-->>App: Full plan JSON

    App->>App: Validate plan completeness
    App->>SD: Persist TrainingPlanModel + weeks + workouts
    SD-->>App: Success
    App->>U: Navigate to PlanView
```

### Actor responsibilities

| Actor | Responsibility |
|---|---|
| iOS App | Form validation, loading state, result routing, plan diff on refresh |
| evaluate-feasibility | All feasibility computation (deterministic); delegates only explanation text to Haiku |
| Claude Haiku | Writes `explanation_text` in plain English from the deterministic result — never makes the feasibility decision |
| generate-training-plan | Full plan construction (deterministic algorithm); inserts to Postgres; returns JSON |
| Supabase Postgres | Authoritative plan storage; source for Realtime updates |
| SwiftData | Local-first plan storage; optimistic UI source |

### Failure modes

| Failure | Behavior |
|---|---|
| Edge Function timeout (>30s) | iOS shows "Plan generation is taking longer than expected" with retry button |
| Partial plan JSON (network cut mid-response) | iOS validates completeness (all weeks present, no missing workouts); if incomplete, discard and retry |
| Claude Haiku unavailable | `evaluate-feasibility` returns with `explanation_text = null`; iOS shows a generic explanation fallback |
| DB insert fails in `generate-training-plan` | Edge Function returns 500; iOS shows error with retry; does not show partial plan |

### Notes

- The `generate-training-plan` function both inserts to Postgres AND returns the plan JSON. This avoids a round-trip fetch.
- On plan refresh: iOS client applies the diff (see Section 10 of the Agent Guide) rather than deleting and reinserting everything.
- The `plan_preferences_snapshot` is embedded in the generation request so the plan reflects preferences at generation time, even if preferences change later.

---

## Flow 3 — Live Run Tracking

### Purpose

The most technically complex and failure-sensitive flow. Covers the full lifecycle of a run: start, GPS lock, live coaching, Live Activity updates, run end, and post-run writes. Several background-mode and audio session configurations are critical here.

```mermaid
sequenceDiagram
    participant U as User
    participant App as iOS App (RunTrackingViewModel)
    participant GPS as CLLocationManager
    participant HK as HealthKit HR Stream
    participant CRE as CoachingRulesEngine
    participant TTS as AVSpeechSynthesizer
    participant Haptic as UIImpactFeedbackGenerator
    participant LA as ActivityKit (Live Activity)
    participant SD as SwiftData
    participant Sync as SupabaseSyncService

    U->>App: Tap "Start Run"
    App->>App: State → .waitingForGPS
    App->>GPS: startUpdatingLocation()
    Note over GPS: allowsBackgroundLocationUpdates = true<br/>pausesLocationUpdatesAutomatically = false

    GPS-->>App: First CLLocation (GPS locked)
    App->>App: State → .active
    App->>LA: Activity.request(attributes:contentState:)
    LA-->>App: Live Activity started (Lock Screen / Dynamic Island)
    App->>HK: Start HKAnchoredObjectQuery for heartRate
    App->>App: Configure AVAudioSession (.playback + .mixWithOthers)

    loop Every location update (every ~5m)
        GPS-->>App: CLLocation
        App->>App: Update distance, elapsed time, current pace
        App->>CRE: evaluate(update: RunUpdate, policy: CoachingPolicy)
        CRE-->>App: [CoachingCue]
        loop Each cue
            App->>App: RateLimiter.shouldDeliver(cue:)?
            alt Allowed
                alt cueType = voice
                    App->>TTS: AVSpeechUtterance enqueue
                    TTS-->>U: Audio cue (e.g. "Pace a bit slow")
                else cueType = haptic
                    App->>Haptic: impactOccurred()
                end
            end
        end
        App->>LA: activity.update(using: ContentState)
    end

    loop Every heartRate sample from HealthKit
        HK-->>App: HR sample (BPM)
        App->>CRE: evaluate HR zone change
        CRE-->>App: HeartRateZoneChange cue (if zone changed)
    end

    U->>App: Tap "End Run"
    App->>GPS: stopUpdatingLocation()
    App->>HK: Stop HR query
    App->>App: State → .ended
    App->>App: Encode route buffer → Google Polyline string
    App->>App: Compute final metrics (distance, duration, avg pace, splits)
    App->>SD: Write CompletedRunModel
    SD-->>App: Success
    App->>HK: writeWorkout(HKWorkout with distance, energy, duration)
    HK-->>App: Success
    App->>LA: activity.end(dismissalPolicy: .after(+5 min))
    App->>Sync: Enqueue CompletedRun upload
    App->>U: Navigate to RunSummaryView

    Note over Sync: Background upload
    Sync->>Sync: Upload CompletedRunModel to Supabase
```

### Actor responsibilities

| Actor | Responsibility |
|---|---|
| CLLocationManager | Raw GPS data; must be configured for continuous background delivery |
| RunTrackingViewModel | State machine, metric aggregation, segment sequencing |
| CoachingRulesEngine | Pure logic — evaluates triggers against run state and policy; no I/O |
| RateLimiter | Throttles same-type cues; safety cues always bypass |
| AVSpeechSynthesizer | Voice cue delivery; must not interrupt background music |
| ActivityKit | Lock Screen / Dynamic Island metrics during run |
| HealthKit | HR stream source (optional); workout destination (write on end) |
| SwiftData | Primary run storage; written immediately on run end |
| SupabaseSyncService | Async upload; may happen after app backgrounded |

### Failure modes

| Failure | Behavior |
|---|---|
| GPS signal lost mid-run | Use last known pace for up to 10 seconds; after 10s, pause coaching cues; haptic pulse to alert user; resume coaching when signal returns |
| Background location suspended | Prevented by `allowsBackgroundLocationUpdates = true` + `UIBackgroundModes` entry. If this is not configured, iOS will silently suspend location after screen lock. |
| Audio session interruption (phone call) | `AVAudioSessionInterruptionNotification` received → pause coaching; resume when `interruptionType == .ended` |
| HealthKit write fails on run end | Log error to Sentry; do not block the user from seeing their summary; retry once on next app foreground |
| App terminated mid-run | Live Activity remains visible until timeout; run data is lost unless a background task writes incrementally (V1: accept this limitation; note in V2 backlog) |
| Structured workout segment time overruns | If user is still in the warmup segment 3x longer than expected, log a coaching cue suggesting they transition manually; never force-advance the segment |

### Timing notes

- Live Activity updates: every 5 seconds during active run (not every GPS update, to reduce battery impact)
- Coaching cue evaluation: every GPS update (~every 5m of movement)
- HR zone evaluation: every HealthKit HR sample delivery (~every 5 seconds when available)
- Audio session configuration: once per run, before first cue delivery

---

## Flow 4 — NLP Preference Update

### Purpose

The natural-language customization flow. Users type a preference in plain English; the app translates it into a structured patch; the user confirms before any change is applied. The schema validation gate is load-bearing: a malformed patch must never reach `CoachingPreferencesModel`.

```mermaid
sequenceDiagram
    participant U as User
    participant App as iOS App
    participant NLP as Edge Fn: parse-nlp-preferences
    participant Haiku as Claude Haiku
    participant SD as SwiftData
    participant PE as PolicyEvaluator
    participant Sync as SupabaseSyncService

    U->>App: Navigate to Customization → NLP Input
    U->>App: Type "only tell me when I am too slow"
    U->>App: Tap Submit

    App->>App: Show loading state
    App->>NLP: POST {user_input, current_preferences_snapshot}
    NLP->>Haiku: Structured prompt + schema + user_input + current_preferences
    Note over Haiku: System prompt instructs: return ONLY<br/>a PreferencePatch JSON object.<br/>No explanation. No extra keys.
    Haiku-->>NLP: {"alert_too_fast": false, "alert_too_slow": true}
    NLP->>NLP: Validate response against PreferencePatch schema
    NLP-->>App: {patch: {alert_too_fast: false, alert_too_slow: true}}

    App->>App: Decode patch as PreferencePatchDTO
    alt Decode fails or patch is empty
        App->>U: Show "Couldn't understand that, try rephrasing"
    else Valid patch
        App->>U: Show confirmation diff sheet:
        Note over U,App: "These settings will change:<br/>• Pace-too-fast alerts: On → Off"
        alt User confirms
            U->>App: Tap Confirm
            App->>SD: Apply patch to CoachingPreferencesModel
            SD-->>App: Updated model
            App->>PE: evaluate(preferences:) → CoachingPolicy
            PE-->>App: Updated CoachingPolicy
            App->>Sync: Enqueue coaching_preferences upsert
            App->>U: Show success state
        else User cancels
            U->>App: Tap Cancel
            App->>App: Discard patch (no change)
        end
    end
```

### Actor responsibilities

| Actor | Responsibility |
|---|---|
| iOS App | Request serialization, diff display, patch application gating |
| parse-nlp-preferences Edge Function | Prompt construction, schema enforcement, response validation |
| Claude Haiku | Translates natural language into structured JSON — never decides feasibility or generates plans |
| PreferencePatch schema validator | Rejects unknown keys; rejects non-boolean values for boolean fields; returns empty patch for unrecognizable input |
| PolicyEvaluator | Immediately recomputes `CoachingPolicy` from updated preferences — active runs pick up new policy on next evaluation tick |
| SupabaseSyncService | Async background sync of updated preferences to Postgres |

### Failure modes

| Failure | Behavior |
|---|---|
| Claude returns invalid JSON | Edge Function catches, returns `{patch: {}}`; iOS shows "try rephrasing" |
| Claude returns unknown keys | Schema validator strips unknown keys before returning to iOS; a valid but partial patch is still usable |
| User input is contradictory | e.g., "tell me everything but also nothing" → Claude returns `{}`; iOS shows "try rephrasing" |
| Haiku model unavailable (503) | Edge Function returns 503; iOS shows "Coaching assistant is temporarily unavailable — adjust settings manually" with a link to the settings screen |
| Sync fails after patch applied | Preference is applied locally (SwiftData) immediately; background sync retries via offline queue; local state is always authoritative |

### Security note

The system prompt explicitly instructs Claude to return only valid JSON matching the schema. The iOS client additionally decodes the response using `JSONDecoder` with a strict `PreferencePatchDTO` type — any extra fields or invalid types cause the decode to fail, which shows the "try rephrasing" message. This prevents prompt injection from corrupting preferences.

---

## Flow 5 — HealthKit Sync

### Purpose

Bidirectional: the app writes workouts TO HealthKit after a run, and imports workouts FROM HealthKit that may have been recorded externally (e.g., another app). The `healthkit_uuid` field is the deduplication key that prevents double-counting.

```mermaid
sequenceDiagram
    participant App as iOS App
    participant HKA as HealthKitAdapter
    participant HKS as HKHealthStore
    participant SD as SwiftData
    participant Sync as SupabaseSyncService
    participant DB as Supabase Postgres

    Note over App,DB: Path A — Write in-app run to HealthKit
    App->>App: Run completes (RunTrackingViewModel.ended)
    App->>HKA: writeWorkout(completedRun: CompletedRunModel)
    HKA->>HKA: Check HKWorkoutType authorization
    alt Authorized
        HKA->>HKS: HKHealthStore.save(HKWorkout)
        HKS-->>HKA: Success + HKWorkout.uuid
        HKA-->>App: healthkitUUID set on CompletedRunModel
    else Denied
        HKA-->>App: .denied error (logged, not surfaced to user)
    end

    Note over App,DB: Path B — Import from HealthKit on foreground
    App->>HKA: readRecentWorkouts(since: lastSyncDate)
    HKA->>HKS: HKSampleQuery for HKWorkoutType since date
    HKS-->>HKA: [HKWorkout]
    loop Each HKWorkout
        HKA->>SD: Fetch CompletedRunModel where healthkitUUID = workout.uuid.uuidString
        alt UUID already exists
            SD-->>HKA: Existing model found
            HKA->>HKA: Skip (no duplicate)
        else New workout
            SD-->>HKA: Not found
            HKA->>HKA: Build CompletedRunModel from HKWorkout
            HKA->>SD: Write new CompletedRunModel
            SD-->>HKA: Success
            HKA->>Sync: Enqueue upload
        end
    end
    Sync->>DB: Upsert new completed_runs rows

    Note over App,DB: Path C — Background delivery
    HKS->>App: HKObserverQuery fires (new data available)
    App->>App: Trigger Path B flow in background
```

### Actor responsibilities

| Actor | Responsibility |
|---|---|
| HealthKitAdapter | Authorization checks, read/write abstraction, deduplication logic |
| HKHealthStore | iOS HealthKit storage; authorization is per-type |
| SwiftData | Deduplication via `healthkit_uuid` unique constraint |
| SupabaseSyncService | Uploads newly imported workouts to Postgres |

### Failure modes

| Failure | Behavior |
|---|---|
| HealthKit authorization denied for `HKWorkoutType` write | Log error silently; `healthkitUUID` on `CompletedRunModel` remains nil; app continues normally |
| HealthKit authorization denied for read | Path B is skipped entirely; no import, no crash |
| `HKHealthStore.save` returns error | Sentry breadcrumb added; one silent retry; if second fails, mark as "HealthKit sync failed" in run detail view |
| Background delivery not granted | App falls back to foreground-only import (triggered on `scenePhase == .active`); no crash |
| Two apps record the same run | Both appear as HealthKit workouts with different UUIDs; both imported as separate `CompletedRunModel` entries; user can manually delete duplicates |

### Authorization check pattern

```
Before every HealthKit read or write:
  1. Check HKHealthStore.authorizationStatus(for: type)
  2. If .notDetermined → call requestAuthorization (may show system dialog)
  3. If .denied → return .denied error immediately; do not attempt operation
  4. If .sharingAuthorized → proceed
```

Never assume that a previous `requestAuthorization` call means all types are authorized. Check per-type each time.

### HealthKit data in stats

Calories from HealthKit (`activeEnergyBurned`) are displayed in the run detail view and weekly stats. If HealthKit is not authorized:
- Calorie fields show "—" (not "0")
- No error message is shown unless the user taps to enable

---

## Appendix — Data Ownership Summary

| Data | Owner | Local store | Remote store | Sync direction |
|---|---|---|---|---|
| Runner profile | User | SwiftData | Supabase Postgres | App → Supabase |
| Goals | User | SwiftData | Supabase Postgres | App → Supabase |
| Training plan + workouts | Server-generated, user-editable | SwiftData | Supabase Postgres | Supabase → App; user edits App → Supabase |
| Completed runs | User | SwiftData | Supabase Postgres + HealthKit | App → Supabase + HealthKit |
| Coaching preferences | User | SwiftData | Supabase Postgres | App → Supabase |
| Achievements | User | SwiftData | Supabase Postgres | App → Supabase |
| Route polylines | User | SwiftData (embedded) | Supabase Storage | App → Supabase |
| Reference tables (workout types, badge definitions, pace zones) | System | None (fetched on demand) | Supabase Postgres | Supabase → App (read-only) |
