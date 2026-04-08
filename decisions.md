# Race Prep — Architecture Decisions Log

This file records all [DECISION] entries from the agent engineering guide. Each entry includes the chosen value, rationale, and the step number where the decision was made.

---

## Decision 1 — iOS Minimum Deployment Target
**Chosen:** iOS 17.0
**Rationale:** SwiftData requires iOS 17; enables local-first persistence without Core Data boilerplate.
**Step:** 1

---

## Decision 2 — Analytics Vendor
**Chosen:** PostHog
**Rationale:** Open-source, self-hostable, strong iOS SDK, simpler pricing at indie scale, no Google dependency chain. Alternative considered: Amplitude.
**Step:** 3

---

## Decision 3 — Crash Reporting Vendor
**Chosen:** Sentry
**Rationale:** No Firebase dependency chain, cleaner Swift SDK, superior release health tracking. Alternative considered: Firebase Crashlytics.
**Step:** 3

---

## Decision 4 — Route Encoding Format
**Chosen:** Google Encoded Polyline format (5 decimal places, ~1m accuracy)
**Rationale:** Compact string representation reduces SwiftData storage size and Supabase upload bandwidth compared to raw coordinate arrays.
**Step:** 11

---

## Decision 5 — Sync Conflict Resolution Strategy
**Chosen:** Local wins for `is_edited_by_user = true` workouts; server wins for plan content; last-write-wins (by `updated_at`) for preferences.
**Rationale:** Preserves user intent for direct workout edits while allowing the server to be authoritative for generated plan content.
**Step:** 17
