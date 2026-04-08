# Race Prep — V1 Test Cases

This document defines all V1 test scenarios. It does not contain test code — each scenario is a description used by a developer or Claude agent to write the actual test. Coverage is organized by feature area, then by test type (Unit → Integration → UI).

## Testing philosophy

- **Deterministic business logic** (feasibility engine, coaching rules, plan constraints, achievement engine) must have full unit test coverage. These are the highest-value tests.
- **Supabase integration tests** run against a local Supabase instance (`supabase start`). Use the test-specific database user with known seed data.
- **UI tests** cover critical end-to-end user journeys on the iOS simulator. Mock all network calls in UI tests.
- **No test should call the real Anthropic API.** The `parse-nlp-preferences`, `evaluate-feasibility`, and `generate-recap` Edge Functions must be mockable. All services behind protocols receive mock implementations in tests.
- **HealthKit tests** use a mock `HKHealthStore` — do not write to the real store in CI.

---

## 1. Auth and Onboarding

### Unit Tests

**1.1 — AuthViewModel emits authenticated state on successful email sign-in**
- Given: mocked `SupabaseClient` that returns a valid `Session`
- When: `signInWithEmail(email:password:)` is called with valid credentials
- Then: `AuthViewModel.session` becomes non-nil within 1 second

**1.2 — AuthViewModel emits error message on wrong password**
- Given: mocked `SupabaseClient` that returns an auth error
- When: `signInWithEmail` is called
- Then: `AuthViewModel.error` is set to a non-empty localized string; `session` remains nil

**1.3 — AuthViewModel session restores from keychain on cold start**
- Given: mocked Supabase SDK returns a previously-stored session from keychain
- When: `AuthViewModel` is initialized
- Then: `session` is populated without calling `signIn`

**1.4 — RunnerProfile validation rejects missing required fields**
- Given: a `ProfileFormState` with `experienceLevel = nil`
- When: `validate()` is called
- Then: returns `.invalid(field: "experienceLevel")`

**1.5 — RunnerProfile validation accepts all-optional fields omitted**
- Given: a `ProfileFormState` with all required fields set and optional fields empty
- When: `validate()` is called
- Then: returns `.valid`

### Integration Tests

**1.6 — Full email sign-up creates user and RunnerProfile in Supabase**
- Given: local Supabase running with empty test database
- When: sign-up with `test@example.com` + profile form submission
- Then: row in `auth.users`, row in `runner_profiles` with correct `user_id`

**1.7 — Google Sign-In token exchange calls signInWithIdToken**
- Given: mocked `GIDSignIn` returns a fake identity token
- When: `signInWithGoogle()` is called
- Then: `supabase.auth.signInWithIdToken(provider: .google, idToken:)` is called exactly once with the fake token

### UI Tests

**1.8 — New user completes full onboarding and lands on Goal Setup**
- Given: fresh app install, no session
- Steps: tap "Get Started" → approve/deny permissions → fill profile form → tap "Continue"
- Expected: `GoalSetupView` is visible

**1.9 — Existing user with completed profile skips onboarding**
- Given: mocked session, `RunnerProfileModel` with `onboardingCompleted = true`
- When: app launches
- Then: `GoalSetupView` or `DashboardView` is shown; `WelcomeView` is never shown

**1.10 — Sign-out clears session and navigates to auth screen**
- Given: authenticated user on Dashboard
- When: user taps Sign Out in Settings
- Then: `AuthView` is shown; `MainTabView` is dismissed

---

## 2. Goal Setup and Feasibility Engine

### Unit Tests

**2.1 — VDOT calculator returns correct estimate for known inputs**
- Given: recent 5K time = 25:00 (1500 seconds)
- When: `VDOTCalculator.estimate(raceDistance: "5k", timeSeconds: 1500)` is called
- Then: returns VDOT value within ±1 of the reference value from Jack Daniels Running Formula (expected: ~43)

**2.2 — VDOT calculator predicts marathon time within expected range**
- Given: VDOT = 50
- When: `VDOTCalculator.predictTime(raceDistance: "marathon", vdot: 50)` is called
- Then: returns value within ±120 seconds of the known reference (expected: ~3:29:00)

**2.3 — Feasibility labels correctly for a clearly achievable goal**
- Given: current 5K = 28:00, target = 25:00, 16 weeks available
- When: `FeasibilityRules.evaluate(...)` is called
- Then: `feasibility_label == "green"`

**2.4 — Feasibility labels red for insufficient time window**
- Given: race_type = "marathon", goal_date = 10 weeks from now (below 18-week minimum)
- When: `FeasibilityRules.evaluate(...)` is called
- Then: `feasibility_label == "red"`, `risk_factors` contains a weeks-related message

**2.5 — Feasibility labels red for unrealistic pace target**
- Given: current 5K = 35:00, target = sub-20:00, 8 weeks available
- When: `FeasibilityRules.evaluate(...)` is called
- Then: `feasibility_label == "red"`, `gap_seconds` is negative and large

**2.6 — Feasibility returns at least one alternative for red goals**
- Given: any red-label input
- When: `FeasibilityRules.evaluate(...)` is called
- Then: `suggested_alternatives` has at least 1 entry with valid `race_type`, `target_time_seconds`, and `goal_date`

**2.7 — 10% weekly mileage cap: required increase is computed correctly**
- Given: current weekly mileage = 20 miles, target race requires avg 40 miles/week, 8 weeks available
- When: mileage progression is computed
- Then: the required weekly increase exceeds 10%, contributing to a yellow or red label

### Integration Tests

**2.8 — evaluate-feasibility Edge Function returns valid schema**
- Given: local Supabase running, `evaluate-feasibility` function served
- When: valid request body is posted
- Then: response matches the defined TypeScript response schema; `feasibility_label` is one of `"green" | "yellow" | "red"`

**2.9 — Goal row is written to Supabase with correct feasibility_label**
- Given: local Supabase, authenticated user
- When: goal setup form is submitted with a green-label goal
- Then: `goals` table contains a row with `feasibility_label = "green"` for the user

### UI Tests

**2.10 — Red feasibility goal shows alternative suggestion screen**
- Given: mocked feasibility response returning `"red"` with one alternative
- When: user submits a goal form
- Then: `FeasibilityAlternativesView` is shown before any plan generation begins

**2.11 — User accepts alternative and goal is updated**
- Given: `FeasibilityAlternativesView` is shown with one alternative
- When: user taps the alternative
- Then: goal form values update to the alternative's values; tapping "Generate Plan" proceeds with updated values

**2.12 — User proceeds past red warning with original goal**
- Given: `FeasibilityAlternativesView` is shown
- When: user taps "Proceed Anyway"
- Then: plan generation is called with the original goal values

---

## 3. Training Plan Generator

### Unit Tests

**3.1 — Marathon plan has correct phase structure**
- Given: 18-week marathon plan output
- When: phases are extracted from weeks
- Then: weeks 1–8 are "base", 9–14 are "build", 15–16 are "peak", 17–18 are "taper"

**3.2 — Cutback week inserted at correct cadence**
- Given: any plan of 12+ weeks
- When: weeks are inspected
- Then: every 4th week (weeks 4, 8, 12, …) has focus = "cutback" and planned_mileage < the prior week

**3.3 — Beginner plan does not include intervals in first 4 weeks**
- Given: runner with `experience_level = "beginner"`, any race type
- When: plan is generated
- Then: weeks 1–4 contain no workout with `workout_type = "intervals"`

**3.4 — Long run never exceeds 22 miles in a marathon plan**
- Given: any marathon plan
- When: all workouts with `workout_type = "long"` are inspected
- Then: `planned_distance <= 22.0` for every long run

**3.5 — No consecutive hard workout days**
- Given: any generated plan
- When: each week is inspected for adjacent days
- Then: no two adjacent days both have `workout_type` of "tempo" or "intervals"

**3.6 — is_edited_by_user = true workout is not overwritten by plan refresh**
- Given: a future workout with `isEditedByUser = true`
- When: `TrainingPlanService.applyRefreshedPlan(...)` is called with a new plan that covers the same date
- Then: the workout retains its user-edited values unchanged

**3.7 — Plan refresh does not insert makeup run on following day**
- Given: a missed workout on Monday
- When: plan adaptation is triggered
- Then: Tuesday's workout is not modified to include extra mileage to compensate for Monday

**3.8 — Workouts are only scheduled on user's available days**
- Given: runner with `availableDays = ["monday", "wednesday", "saturday"]`
- When: plan is generated
- Then: no workouts with `workout_type != "rest"` are scheduled on Tuesday, Thursday, Friday, or Sunday

### Integration Tests

**3.9 — generate-training-plan returns valid schema for all four race types**
- Given: local Supabase running
- When: plan generation is called for "5k", "10k", "half_marathon", "marathon"
- Then: each response contains a valid plan with the correct minimum number of weeks

**3.10 — Plan writes to SwiftData with correct relationships**
- Given: plan JSON returned from Edge Function
- When: `TrainingPlanService.persist(plan:context:)` is called
- Then: one `TrainingPlanModel`, N `TrainingWeekModel` children, M `WorkoutModel` grandchildren — all correctly linked

### UI Tests

**3.11 — Plan view shows correct week and day structure**
- Given: a plan with 3 weeks loaded into SwiftData
- When: `PlanView` is shown
- Then: 3 week sections are visible; today's workout is highlighted

**3.12 — Tapping a workout opens detail sheet**
- Given: `PlanView` with at least one workout
- When: user taps a workout cell
- Then: `WorkoutDetailView` sheet is presented showing purpose, target pace, and distance

**3.13 — User edits a workout and edit persists after plan refresh**
- Given: a planned workout shown in `WorkoutDetailView`
- When: user changes the distance and saves
- Then: `isEditedByUser = true` and the new distance is shown even after a plan refresh is applied

---

## 4. Run Tracking

### Unit Tests

**4.1 — RunTrackingViewModel transitions from idle to waitingForGPS on start**
- Given: `RunTrackingViewModel` in `.idle` state, mocked GPS service
- When: `startRun()` is called
- Then: state becomes `.waitingForGPS`

**4.2 — RunTrackingViewModel transitions to active on first GPS fix**
- Given: state is `.waitingForGPS`
- When: first `CLLocation` is delivered by mock GPS service
- Then: state becomes `.active`

**4.3 — Pace calculation is accurate**
- Given: 1.0 mile completed in exactly 600 seconds (10:00/mile)
- When: `PaceCalculator.avgPace(distanceMiles: 1.0, durationSeconds: 600)` is called
- Then: returns 600.0 ± 0.1 seconds/mile

**4.4 — Polyline encoding roundtrip preserves coordinates within 1 meter**
- Given: an array of 100 known `CLLocationCoordinate2D` values
- When: encoded to polyline string and decoded back
- Then: each decoded coordinate is within 1 meter of the original

**4.5 — Structured workout segment sequencer advances on distance target**
- Given: a warmup segment with `targetDistance = 0.5 miles`, current distance = 0.0
- When: current distance reaches 0.5 miles
- Then: `currentSegment` advances to the first interval; `IntervalTransition` cue is emitted

**4.6 — CompletedRun avgPace computed correctly from distance and duration**
- Given: `actualDistanceMiles = 3.1`, `actualDurationSeconds = 1800`
- When: `CompletedRunModel` is created
- Then: `avgPaceSecondsPerMile` = 1800 / 3.1 ≈ 580.6

### Integration Tests

**4.7 — Simulated GPS track produces correct total distance**
- Given: a sequence of 20 `CLLocation` points simulating a known 3-mile route
- When: fed to `GPSTrackingService`
- Then: accumulated distance is within 0.05 miles of 3.0

**4.8 — Post-run CompletedRunModel has correct fields**
- Given: a simulated run with known distance and duration
- When: run ends and `CompletedRunModel` is written to SwiftData
- Then: all fields (`actualDistanceMiles`, `actualDurationSeconds`, `avgPaceSecondsPerMile`, `startedAt`, `endedAt`, `routePolyline`) are correctly populated

**4.9 — HealthKit workout is written on run completion**
- Given: mocked `HKHealthStore`
- When: a run completes
- Then: `HKHealthStore.save(_:withCompletion:)` is called once with an `HKWorkout` matching the run's distance and duration

### UI Tests

**4.10 — User starts, pauses, resumes, and ends a run**
- Given: mocked GPS service delivering locations
- Steps: tap "Start" → state shows "Waiting for GPS" → GPS fix → metrics display updates → tap "Pause" → tap "Resume" → tap "End"
- Expected: post-run summary screen is shown with distance > 0

**4.11 — Manual run entry form creates a CompletedRunModel**
- Given: `ManualRunEntryView` is shown
- When: user enters distance = 5.0 miles, duration = 45:00, taps Save
- Then: a `CompletedRunModel` with `actualDistanceMiles = 5.0` and `actualDurationSeconds = 2700` exists in SwiftData

**4.12 — Run summary screen shows correct values**
- Given: a completed run of 3.1 miles in 30:00
- When: `RunSummaryView` is shown
- Then: "3.1 mi", "30:00", and "9:41/mi" (±5 seconds) are visible

---

## 5. Live Coaching Engine

### Unit Tests

**5.1 — PaceTooFast trigger fires when pace exceeds target by threshold**
- Given: `targetPaceSecondsPerMile = 600`, `toleranceSecs = 15`, `currentPace = 580` (20 sec faster)
- When: `CoachingRulesEngine.evaluate(update:policy:)` is called
- Then: result contains `.paceTooFast`

**5.2 — PaceTooFast trigger does NOT fire when within tolerance**
- Given: `targetPace = 600`, `tolerance = 15`, `currentPace = 590` (10 sec faster)
- When: engine is evaluated
- Then: result does NOT contain `.paceTooFast`

**5.3 — PaceTooSlow trigger fires correctly**
- Given: `targetPace = 600`, `tolerance = 15`, `currentPace = 620` (20 sec slower)
- When: engine is evaluated
- Then: result contains `.paceTooSlow`

**5.4 — Rate limiter blocks same trigger type within minimum interval**
- Given: `minimumIntervalSeconds = 30`, `PaceTooFast` cue delivered at time T
- When: another `PaceTooFast` cue is attempted at T + 20 seconds
- Then: `shouldDeliver` returns `false`

**5.5 — Rate limiter allows same trigger type after minimum interval**
- Given: `PaceTooFast` delivered at time T
- When: another `PaceTooFast` is attempted at T + 31 seconds
- Then: `shouldDeliver` returns `true`

**5.6 — safetyCritical cue bypasses rate limiter**
- Given: `safetyCritical` cue attempted 5 seconds after the previous one
- When: `shouldDeliver` is called
- Then: returns `true` regardless of interval

**5.7 — alertTooFast = false suppresses PaceTooFast entirely**
- Given: `CoachingPolicy` with `alertTooFast = false`
- When: engine is evaluated with a pace 30 sec/mile faster than target
- Then: result does NOT contain `.paceTooFast`

**5.8 — HeartRateZone boundaries computed correctly**
- Given: age range "30-39" (midpoint 35), Tanaka formula: 208 - 0.7 * 35 = 183.5 max HR
- When: `HeartRateZoneCalculator.zone(bpm: 146, maxHR: 183.5)` is called
- Then: returns `.zone4` (80% = 146.8 BPM → zone 4 boundary)

**5.9 — SplitComplete trigger fires at correct mile marker**
- Given: distance was 0.95 miles, now 1.05 miles (crossed 1.0 mile)
- When: engine is evaluated
- Then: result contains `.splitComplete(splitNumber: 1, ...)`

### Integration Tests

**5.10 — AVSpeechSynthesizer does not re-queue a cue already in the speech queue**
- Given: `SpeechCueService` with a cue queued for "Pace too slow"
- When: another "Pace too slow" cue is requested while the first is still in queue
- Then: `AVSpeechSynthesizer.speak()` is called only once

**5.11 — Audio session category is set to playback with mixWithOthers**
- After `AudioSessionConfigurator.configureForRunCoaching()` is called:
- `AVAudioSession.sharedInstance().category == .playback`
- `AVAudioSession.sharedInstance().categoryOptions.contains(.mixWithOthers) == true`

---

## 6. Customization System

### Unit Tests

**6.1 — PreferencePatch application changes only specified fields**
- Given: `CoachingPreferencesModel` with all fields set to default values
- When: a `PreferencePatchDTO` with only `alertTooFast: false` is applied
- Then: `alertTooFast == false`; all other fields are unchanged

**6.2 — PreferencePatch with unknown field is ignored without error**
- Given: a JSON patch containing an unrecognized key `"notify_on_pr": true`
- When: decoded and applied
- Then: application succeeds; no field changes; no crash

**6.3 — PreferencePatch with missing all optional fields is a no-op**
- Given: an empty JSON object `{}`
- When: decoded and applied
- Then: `CoachingPreferencesModel` is unchanged

**6.4 — PolicyEvaluator output reflects preference changes**
- Given: initial preferences with `alertTooFast = true`
- When: `alertTooFast` is changed to `false` and `PolicyEvaluator.evaluate(preferences:)` is called
- Then: returned `CoachingPolicy.alertTooFast == false`

**6.5 — NLPParserClient correctly serializes current_preferences in request**
- Given: a `CoachingPreferencesDTO` with specific values
- When: `NLPParserClient.parsePreferenceUpdate(...)` assembles the request
- Then: the serialized request body contains the current preferences accurately

### Integration Tests

**6.6 — parse-nlp-preferences Edge Function maps "only tell me when too slow" correctly**
- Given: local Supabase + mocked Anthropic response returning `{"alert_too_fast": false, "alert_too_slow": true}`
- When: Edge Function is called with `user_input = "only tell me when I am too slow"`
- Then: response patch contains `alertTooFast: false`, `alertTooSlow: true`

**6.7 — Updated preferences sync to Supabase coaching_preferences table**
- Given: local Supabase, authenticated user with existing preferences row
- When: preferences are updated via NLP and synced
- Then: `coaching_preferences` table row for the user has the updated values

### UI Tests

**6.8 — NLP input shows confirmation diff screen before applying**
- Given: `CustomizationNLPView` is shown with `alertTooFast = true`
- When: user types "stop telling me when I'm going too fast" and submits
- Then: a confirmation sheet is shown listing "Pace-too-fast alerts: On → Off" before any change is applied

**6.9 — Settings screen and NLP preferences reflect the same underlying values**
- Given: user updates `alertTooFast` to `false` via NLP
- When: user opens the coaching settings screen
- Then: the pace-too-fast toggle shows `Off`

---

## 7. Stats and Progress

### Unit Tests

**7.1 — Weekly mileage aggregation handles week boundary correctly**
- Given: a run on Sunday 11:58 PM (end of week) and a run on Monday 12:02 AM (start of next week)
- When: `StatsCalculator.weeklyMileage(runs:weekOf:)` is called for each respective week
- Then: each run appears in exactly one week's total; neither week double-counts

**7.2 — Streak calculation resets on a day with a missed run workout**
- Given: runs on Mon, Tue, Wed (streak = 3); Thursday has a scheduled run but no `CompletedRunModel`
- When: streak is computed on Friday
- Then: `currentStreak == 0` (streak was broken Thursday)

**7.3 — Rest day in plan does not break streak**
- Given: runs on Mon, Tue; Wednesday has `WorkoutModel.workoutType = "rest"`; no run on Wednesday
- When: streak is computed on Thursday
- Then: `currentStreak == 3` (Wednesday rest day preserved streak)

**7.4 — Completion rate excludes rest days from denominator**
- Given: a week with 4 planned run workouts + 3 rest days; user completed 3 of the 4 runs
- When: `StatsCalculator.completionRate(week:)` is called
- Then: returns `0.75` (3 of 4), not `3/7`

**7.5 — Pace trend returns correct sign for improving performance**
- Given: 10 runs with paces that decrease by 5 sec/mile each week (getting faster)
- When: `StatsCalculator.paceTrend(runs:)` is called
- Then: `paceTrendSecondsPerMilePerWeek < 0` (negative = improving)

**7.6 — Personal record is only set from finalized completed runs**
- Given: an in-progress run (no `endedAt`) and a completed run
- When: PRs are computed
- Then: only the completed run contributes to the PR

### Integration Tests

**7.7 — Stats dashboard loads correctly with no Supabase connection (offline)**
- Given: `StatsViewModel` loaded with data from SwiftData only (Supabase unreachable)
- When: `load(runs:workouts:)` is called
- Then: all computed stats return valid values without error

**7.8 — Race prediction updates after new runs improve VDOT estimate**
- Given: initial VDOT = 40, three new runs showing improvement to VDOT-implied paces
- When: race prediction is recomputed
- Then: predicted finish time decreases (improves)

### UI Tests

**7.9 — Dashboard shows updated weekly mileage after run completion**
- Given: `DashboardView` with 10 miles this week
- When: a 3-mile run is completed and user returns to Dashboard
- Then: weekly mileage shows 13 miles

**7.10 — Calendar shows completed run with correct color indicator**
- Given: a `CompletedRunModel` for today
- When: `CalendarHistoryView` is shown
- Then: today's cell has the "completed" color indicator (not "missed" or "rest")

**7.11 — Charts render without crash when no data exists**
- Given: a new user with zero completed runs
- When: `StatsView` is shown
- Then: all chart views show an empty state message and do not crash

---

## 8. HealthKit Integration

### Unit Tests

**8.1 — HealthKitAdapter returns graceful error for undetermined authorization**
- Given: mock `HKHealthStore` with `.notDetermined` for all types
- When: `writeWorkout(...)` is called
- Then: function returns a `.unauthorized` error without crashing

**8.2 — HealthKitAdapter handles denied authorization gracefully**
- Given: mock `HKHealthStore` with `.denied` for `HKWorkoutType`
- When: `writeWorkout(...)` is called
- Then: function returns a `.denied` error; no `HKHealthStore.save` is attempted

**8.3 — Calorie query returns 0.0 gracefully when no data exists**
- Given: mock `HKHealthStore` returning empty results for `activeEnergyBurned`
- When: `readCaloriesBurned(for:)` is called
- Then: returns `0.0` without error

**8.4 — healthkit_uuid deduplication prevents double import**
- Given: a `CompletedRunModel` with `healthkitUUID = "abc-123"` already in SwiftData
- When: `HealthKitAdapter` attempts to import an `HKWorkout` with the same UUID
- Then: no new `CompletedRunModel` is created

### Integration Tests

**8.5 — Workout write to mock HKHealthStore contains correct data**
- Given: a `CompletedRunModel` with distance = 5.0 miles, duration = 2700 seconds, calories = 450
- When: `HealthKitAdapter.writeWorkout(completedRun:)` is called with mock store
- Then: the saved `HKWorkout` has matching `totalDistance`, `duration`, and `totalEnergyBurned`

**8.6 — Heart rate stream delivers values to coaching engine callback**
- Given: mock `HKAnchoredObjectQuery` delivering HR samples of 155, 162, 170 BPM
- When: `streamHeartRate(handler:)` is active
- Then: handler is called three times with values 155, 162, 170

---

## 9. Notifications and Achievements

### Unit Tests

**9.1 — Pre-run reminder schedules at correct time**
- Given: workout scheduled for 7:00 AM, `preRunReminderMinutes = 30`
- When: `NotificationScheduler.schedulePreRunReminder(for:minutesBefore:)` is called
- Then: `UNNotificationRequest` trigger fires at 6:30 AM

**9.2 — Achievement engine awards first_run badge exactly once**
- Given: one `CompletedRunModel`, zero existing achievements
- When: `AchievementEngine.evaluate(runs:achievements:)` is called
- Then: returns `[AchievementModel(badgeType: "first_run")]`
- When: called again with the same inputs plus the first_run achievement already present
- Then: returns `[]` (no duplicate)

**9.3 — five_streak badge is awarded only after 5 consecutive days with a run**
- Given: runs on 4 consecutive days
- When: `AchievementEngine.evaluate(...)` is called
- Then: does NOT return `five_streak`
- Given: run added on the 5th consecutive day
- When: evaluated again
- Then: returns `five_streak`

**9.4 — Weekly recap notification is not scheduled for a day not matching preferences**
- Given: `weeklyRecapDay = 1` (Monday), current day = Wednesday
- When: `scheduleWeeklyRecap(dayOfWeek:)` is called
- Then: `UNNotificationRequest` trigger fires on the next Monday, not Wednesday

### Integration Tests

**9.5 — Achievement write to SwiftData syncs to Supabase**
- Given: local Supabase, `AchievementModel` written to SwiftData
- When: `SupabaseSyncService.syncAchievement(...)` is called
- Then: row appears in `achievements` table with correct `badge_type` and `earned_at`

---

## 10. Sync and Offline

### Unit Tests

**10.1 — Offline queue enqueues failed operation**
- Given: `SupabaseSyncService` with no network (mock returns network error)
- When: `syncCompletedRun(...)` is called
- Then: a `SyncQueueItemModel` with `operationType = "upsert"` and `tableName = "completed_runs"` is written to SwiftData

**10.2 — Offline queue retries on next foreground event**
- Given: one `SyncQueueItemModel` in SwiftData, network now available
- When: `processOfflineQueue(context:)` is called
- Then: the queued operation is attempted; on success the `SyncQueueItemModel` is deleted

**10.3 — Offline queue abandons after 10 retries**
- Given: a `SyncQueueItemModel` with `retryCount = 9`, network still unavailable
- When: `processOfflineQueue` is called one more time
- Then: `retryCount` becomes 10 and the item is marked as abandoned (not deleted, for debugging)

**10.4 — Conflict resolution preserves user-edited workout on server plan update**
- Given: local workout with `isEditedByUser = true`, distance = 6.0 miles
- When: a server plan update arrives with the same workout date showing distance = 5.0 miles
- Then: local workout retains distance = 6.0; `isEditedByUser` remains `true`

**10.5 — Server plan update replaces non-user-edited future workouts**
- Given: local workout with `isEditedByUser = false`
- When: server plan update delivers a new workout for the same date
- Then: local workout is replaced with the server version

### Integration Tests

**10.6 — Run completed offline appears in Supabase after network restore**
- Given: `CompletedRunModel` written to SwiftData while Supabase is unreachable (airplane mode simulated)
- When: network becomes available and `processOfflineQueue` runs
- Then: `completed_runs` row exists in local Supabase with correct data

**10.7 — Supabase Realtime plan update triggers SwiftData update**
- Given: local Supabase Realtime subscription active for a `goal_id`
- When: a new `training_plans` row is inserted in Postgres for that `goal_id`
- Then: iOS app receives the Realtime event; `TrainingPlanModel` in SwiftData is updated
