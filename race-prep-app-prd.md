# Race Prep App PRD

## 1. Product Summary

### Working name

Race Prep

### One-line pitch

A mobile-first running coach for iPhone that builds realistic race plans, tracks workouts and progress, gives live pacing guidance during runs, and is deeply customizable in how it coaches each user.

### Product vision

Help everyday runners train for races with plans that are ambitious but honest. The app should feel motivating, adaptive, and personal, while remaining transparent about what is realistically achievable by a target date.

## 2. Problem

Most runners struggle with one or more of these:

- They do not know how to translate a current performance level into a realistic training plan.
- Generic plans are not personalized to their fitness, schedule, injury risk, or preferences.
- Running apps track data well but do not coach well.
- Coaching apps often feel rigid and hard to customize.
- Users lose motivation when progress feels abstract or when plans are either too easy or obviously unrealistic.

## 3. Goals

### Primary goals

- Generate week-by-week and day-by-day training plans for a target race, distance, or finish time.
- Keep plans realistic based on the runner's current fitness, available time, and target date.
- Track runs, workouts, plan adherence, and progression over time.
- Deliver live in-run pacing feedback and coaching cues.
- Make the coaching behavior highly customizable without requiring product rewrites.
- Support account creation, login, cloud sync, and persistent history.
- Use motivational and gamified features to improve consistency and retention.

### Success criteria

- A new user can input current fitness and receive a credible training plan in under 5 minutes.
- A user can complete, skip, reschedule, and review runs with minimal friction.
- A user can personalize coaching preferences in plain English and through settings.
- The app can clearly explain when a goal is unrealistic and offer safer alternatives.

## 4. Non-Goals For V1

- Android parity at launch.
- Full smartwatch-first experience.
- Social feed or creator marketplace.
- Advanced nutrition planning.
- Medical diagnosis or injury treatment advice.

## 5. Target Users

### Primary

- Beginner and intermediate runners training for a 5K, 10K, half marathon, or marathon.
- Users who want structure but not a human coach.
- Users motivated by streaks, milestones, and visible progress.

### Secondary

- Returning runners rebuilding fitness after time off.
- Data-oriented runners who want pace, splits, adherence, fatigue, and trend metrics.

## 6. Core Product Principles

- Honest coaching: the app must reject or reframe unrealistic goals.
- Customizable coaching: users should be able to tune how the app behaves, not just what it displays.
- Offline-capable workout tracking: runs should record reliably even with poor connectivity.
- Motivational without gimmicks: game mechanics should reinforce consistency, not distract from training.
- Explainability: whenever the plan changes, the app should explain why.

## 7. Core User Stories

- As a runner, I want to enter my recent race times and receive a realistic goal recommendation.
- As a runner, I want to choose a goal race and date, then get a daily training calendar.
- As a runner, I want the app to tell me when my goal is too aggressive and offer alternatives.
- As a runner, I want live audio cues during a run so I know whether to slow down or speed up.
- As a runner, I want to customize those cues, including suppressing certain types of feedback.
- As a runner, I want to log workouts manually or by recording them in the app.
- As a runner, I want to see progress trends, personal bests, pace zones, and plan adherence.
- As a runner, I want my data synced to my account so I can recover it on a new device.
- As a runner, I want the app to feel rewarding so I keep coming back.

## 8. Feature Requirements

### 8.1 Onboarding and Accounts

- Email/password sign-up and login.
- Sign in with Apple.
- Profile setup:
  - Age range
  - Gender optional
  - Running experience level
  - Current weekly mileage
  - Current training frequency
  - Recent race results
  - Injury history and training constraints
  - Days available to run
  - Preferred coaching style
- Permissions:
  - Location
  - Notifications
  - Health data read/write
  - Microphone and speech only if voice customization is enabled

### 8.2 Goal Setup

- User can define:
  - Race type: 5K, 10K, half marathon, marathon, custom distance
  - Goal type: finish, finish time, pace target, completion streak
  - Goal date
  - Priority level: conservative, balanced, aggressive
- App computes:
  - Goal feasibility
  - Recommended goal alternatives
  - Suggested weekly mileage range
  - Recommended plan length

### 8.3 Training Plan Generator

- Generate a full training plan by week and by day.
- Support key workout types:
  - Easy runs
  - Long runs
  - Tempo runs
  - Intervals
  - Recovery runs
  - Rest days
  - Cross-training
  - Strength sessions
- Allow plan refresh when:
  - User misses workouts
  - User improves materially
  - User reports fatigue or soreness
  - Schedule changes
  - Race date changes
- Explain each workout:
  - Purpose
  - Target pace or effort
  - Duration or distance
  - Warmup and cooldown guidance

### 8.4 Honest Feasibility Engine

- Every goal request receives a feasibility label:
  - Green: realistic
  - Yellow: ambitious but plausible
  - Red: not realistic by target date
- For red goals, the app should not produce a deceptive plan. It should:
  - Explain the gap between current fitness and target
  - Offer a safer alternate goal
  - Suggest a longer target timeline
  - Highlight risk factors such as injury risk or excessive mileage growth

### 8.5 Run Tracking

- Start, pause, resume, and end a run from the phone.
- GPS route tracking.
- Distance, elapsed time, moving time, average pace, current pace, lap pace, elevation gain, cadence where available.
- Manual workout entry for treadmill or missed recordings.
- Structured workout mode:
  - Warmup
  - Intervals
  - Recoveries
  - Cooldown

### 8.6 Live Coaching

- Real-time pace monitoring against workout targets.
- Voice prompts, haptics, and visual alerts.
- Configurable coaching triggers:
  - Too fast
  - Too slow
  - Split summaries
  - Interval transitions
  - Distance markers
  - Heart rate zones if available
- Configurable coaching style:
  - Minimal
  - Supportive
  - Performance-focused
  - Custom
- Example supported preference:
  - "Do not tell me when my pace is too fast. Only tell me when I am too slow."

### 8.7 Customization System

This is a core differentiator and should be designed as a first-class system, not scattered settings.

- Users can customize:
  - Which live alerts are enabled
  - How often alerts occur
  - Voice versus tone versus haptic cues
  - How workouts are scheduled across weekdays
  - Plan intensity preference
  - Whether to prioritize mileage, speed, consistency, or enjoyment
  - Whether the app auto-adjusts plans after missed runs
  - Motivational style and message frequency
  - Units, data density, privacy defaults, dashboard layout

#### Customization architecture requirement

The app should use a policy/rules layer with structured user preferences, not hardcoded conditionals inside UI screens.

- Example concept:
  - `CoachingPreferences`
  - `PlanPreferences`
  - `NotificationPreferences`
  - `MotivationPreferences`
  - `SafetyPreferences`
- Natural-language commands should be translated into these structured preferences.
- This makes future customization predictable and maintainable.

### 8.8 Progress Tracking and Stats

- Dashboard with:
  - Weekly mileage
  - Longest run
  - Current streak
  - Completion rate
  - Pace trends
  - Goal progress
  - Training load trend
  - Recovery trend
  - Personal records
- Calendar history of completed and missed workouts.
- Race prediction updates over time.
- Charts:
  - Pace versus effort
  - Plan adherence
  - Weekly volume
  - Time in zones
  - Improvement by distance

### 8.9 Motivation and Gamification

- Streaks
- Weekly consistency score
- Badges for milestones
- Leveling system or training rank
- Plan completion celebrations
- Small rewards for discipline, not just speed:
  - Completing all easy runs
  - Respecting recovery days
  - Long-run consistency
- Motivational recap messages
- Optional friend challenges in later phases

## 9. Functional Logic Requirements

### 9.1 Training realism guardrails

The plan generator should include explicit constraints such as:

- Do not recommend abrupt mileage increases.
- Use cutback weeks periodically.
- Match workout density to user experience level.
- Avoid stacking too many hard days.
- Scale paces from recent results and observed training data.
- Prefer effort ranges when confidence is low.

### 9.2 Adaptation logic

- If adherence is low, reduce complexity before reducing motivation.
- If user repeatedly exceeds targets comfortably, consider upgrading training paces.
- If fatigue markers rise, reduce load and insert recovery.
- If a user misses one workout, do not try to cram it into the next day automatically.

### 9.3 Notification logic

- Real-time run alerts should be rate-limited to avoid annoyance.
- Safety-critical alerts take priority over motivational alerts.
- The system should avoid conflicting alerts in a short window.

## 10. UX Requirements

- Mobile-first, optimized for iPhone.
- Large, glanceable workout screen for in-run use.
- One-tap start for planned run of the day.
- Clean contrast for outdoor readability.
- Frictionless completion flow after a workout.
- Easy-to-understand plan view:
  - Today
  - This week
  - Full calendar
- Settings must make customization discoverable without overwhelming new users.

## 11. Technical Architecture

### 11.1 Recommended V1 stack

#### Client

- Native iOS app
- Swift
- SwiftUI
- HealthKit
- Core Location
- ActivityKit and WidgetKit
- UserNotifications
- App Intents
- AVFoundation speech synthesis
- Speech framework for optional voice command parsing
- SwiftData for local-first persistence and offline support

#### Backend

- Supabase
  - Postgres
  - Auth
  - Storage
  - Realtime where useful
  - Edge Functions for plan generation and rule evaluation APIs

#### Analytics and monitoring

- Product analytics tool such as PostHog or Amplitude
- Crash reporting via Sentry or Firebase Crashlytics

#### CI/CD and release

- GitHub for source control
- Xcode Cloud for iOS builds, tests, and TestFlight delivery
- TestFlight for beta distribution

### 11.2 Why native iOS first

- Best fit for background location handling, workout tracking reliability, notifications, speech, HealthKit, and Apple ecosystem integrations.
- Easier to deliver a polished and battery-conscious running experience.
- Lower risk for live coaching accuracy than a cross-platform abstraction in V1.

### 11.3 Suggested app architecture

- `Presentation`
  - SwiftUI screens and view models
- `Domain`
  - Training plan engine
  - Goal feasibility engine
  - Coaching rules engine
  - Achievement engine
- `Data`
  - Local storage
  - HealthKit adapters
  - GPS tracking service
  - Backend sync service
- `Customization`
  - Structured preference models
  - Natural-language preference parser
  - Policy evaluator

Use protocol-based boundaries so the coaching engine, plan engine, and preference parser can evolve independently.

### 11.4 Deployment model

- Environments:
  - Local development
  - Staging
  - Production
- iOS release flow:
  - Pull request checks
  - Automated test build
  - Internal beta via TestFlight
  - Production App Store release
- Backend release flow:
  - Migrations versioned in source control
  - Staging verification before production deploy
  - Environment-specific secrets for auth, analytics, and AI integrations
- Observability:
  - Crash reporting
  - API error logging
  - Notification delivery monitoring
  - Key funnel analytics for onboarding, plan generation, and workout completion

## 12. Proposed Data Model

### Core entities

- User
- RunnerProfile
- Goal
- TrainingPlan
- TrainingWeek
- Workout
- WorkoutSegment
- CompletedRun
- Route
- Split
- Achievement
- CoachingPreferences
- NotificationPreferences
- PlanPreferences
- DevicePermissions

### Example backend ownership model

- User owns profile, goals, plans, completed workouts, preferences, achievements.
- Shared reference tables store workout templates, badge definitions, pace-zone formulas, and coaching policy metadata.

## 13. AI and Rules Strategy

### Recommended approach

Use a hybrid system:

- Deterministic rules for safety, feasibility, progression, and notification behavior.
- Optional AI layer for:
  - Natural-language preference updates
  - Plain-English workout explanations
  - Motivational recap generation

### Reasoning

- Safety and realism should not depend on a probabilistic model.
- Natural-language customization is valuable, but it should compile into structured app settings.
- This architecture keeps the app explainable and testable.

## 14. V1 Scope Recommendation

### Must-have

- Accounts and login
- Goal setup
- Realistic plan generation
- Daily training calendar
- Run tracking with GPS
- Live pace coaching
- Stats dashboard
- Structured customization settings
- Natural-language customization for coaching preferences

### Should-have

- Health sync
- Streaks, badges, and weekly score
- Plan adaptation after missed workouts
- Manual run entry

### Later

- Apple Watch companion
- Social challenges
- Coach marketplace
- Richer recovery scoring
- Advanced race-day nutrition and fueling guidance

## 15. Release Plan

### Phase 1

- PRD finalization
- UX flows
- Data model and API design
- Training rule design

### Phase 2

- iOS app foundation
- Auth and onboarding
- Local workout tracking
- Initial plan generator

### Phase 3

- Live coaching
- Stats and progress views
- Customization engine
- Beta instrumentation

### Phase 4

- TestFlight beta
- Improve realism heuristics based on usage
- Tighten notifications and motivation system

## 16. Risks

- Training plans that feel generic or unrealistic will destroy trust quickly.
- Live pace alerts can become annoying if not configurable and rate-limited.
- GPS and background behavior can be battery-sensitive.
- Natural-language customization can become fragile if not mapped to a strict schema.
- Injury risk rises if progression logic is too aggressive.

## 17. Open Decisions

- Whether V1 should support only iPhone or include Apple Watch from the start.
- Whether premium monetization is subscription-only or deferred until retention is proven.
- Whether users can edit generated plans directly or only through preference changes and rescheduling.
- How much of the plan engine should live on-device versus server-side.

## 18. Recommended Product Positioning

This app should position itself as:

"A customizable running coach that gives you an honest plan, adapts to your life, and pushes you without pretending impossible goals are realistic."

## 19. Immediate Next Deliverables

After this PRD, the next useful artifacts are:

- Feature-prioritized MVP spec
- User flows and wireframes
- Database schema
- Training plan rules spec
- Customization rules schema
- Technical architecture decision record

