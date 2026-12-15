# Gym Tracker

Local-first mobile gym workout tracker that grows into a personal coaching app.
**Everything runs on-device** — no backend, no cloud, no auth, no network calls.

## Stack

- **Flutter** (Material 3, dark mode default)
- **Drift** (SQLite) — local DB with a real migration strategy from day one
- **Riverpod** — state management & DI
- **go_router** — navigation
- **fl_chart** — charts (used from step 7)
- **flutter_local_notifications** — rest timer (used from step 4)

## Getting started

Flutter is installed under `~/flutter` (added to your `~/.bashrc`). If a shell
doesn't see it: `export PATH="$PATH:$HOME/flutter/bin"`.

```bash
flutter pub get
dart run build_runner build      # generates database.g.dart (Drift)
flutter test                     # unit + widget tests
flutter run                      # needs a device/emulator (see below)
```

> **Running on a device:** the Android SDK isn't installed yet. To run on a
> phone/emulator, install Android Studio (or the command-line tools) and run
> `flutter doctor` to finish setup. Unit/widget tests run without it.

After editing any Drift table or converter, regenerate code:

```bash
dart run build_runner build      # or: ...watch, for continuous regen
```

## Architecture

Feature-first under `lib/features/`, clean layering
(presentation → domain → data, dependencies point inward). Analytics,
progression rules and ML inference are written as **pure functions** (no I/O)
so they're unit-testable.

```
lib/
  core/
    database/      Drift tables, enums, converters, AppDatabase, migrations, seed/
    di/            Riverpod providers (appDatabaseProvider)
    gating/        feature-gate logic (pure) + providers
    routing/       go_router config
    theme/         Material 3 dark/light themes
    units/         kg/lb conversion
    utils/         Epley 1RM, date helpers
  features/
    home/          step-1 dashboard (proves the data + gating pipeline)
```

## Data rules (non-negotiable)

1. **Bodyweight + unit are snapshotted onto every Session** (`bodyweightSnapshot`,
   `unitSnapshot`) — historical analytics never assume current bodyweight/unit.
2. **Personal Records are derived** (recomputed from `Sets`), never stored as
   source of truth, so they stay correct after any edit.
3. **Migrations preserve all user data.** New features add tables/columns via
   numbered, additive steps in `core/database/migrations.dart` — never
   drop/recreate a user-data table.

## Feature gating by data volume

All layers are built up-front but locked behind logged-session thresholds
(`core/gating/feature_gate.dart`, easy to tune):

| Sessions | Unlocks |
|---------:|---------|
| 0  | Tracker (log workouts, last session's numbers) |
| 10 | Strength Insights (volume/1RM trends, consistency, muscle balance) |
| 20 | Coaching Rules (overload / plateau / deload / substitution) |
| 30 | ML Predictions (PR-date forecast, progression rate, bodyweight trend) |

Crossing a threshold unlocks the tier automatically — no update needed.

## Build progress

- [x] **Step 1** — project setup, Drift schema + migration scaffolding, feature-gate
      service stub, ~80-exercise seed.
- [x] **Step 2** — Exercise library: browse, live search, filter by muscle/equipment,
      add & delete custom exercises, detail view.
- [x] **Step 3** — Templates: create splits, assign exercises via picker, reorderable
      items, per-exercise target set/rep steppers.
- [x] **Step 4** — Active session: start from template/empty, **date picker for
      backdating**, big +/- steppers, last-time prefill, rest timer + notification,
      bodyweight+unit snapshot, finish/discard.
- [x] **Step 5** — History: month **calendar** with dots on trained days, tap a day
      to list sessions, session detail + summary (volume/sets/duration). *(you are here)*
- [x] **Step 6** — Profile & body (height/sex/goal/unit, weight+measurement log,
      BMI) **+ derived PRs view** (best e1RM, heaviest, most reps, best set volume —
      recomputed from sets, never stored).
- [x] **Step 7** — Dashboard: streak, this-week & total counts, **volume-per-workout
      and est. 1RM trend charts** (fl_chart), top records, quick nav, and feature-tier
      cards with unlock-progress bars. *(you are here)*
- [x] **Step 8** — Analytics (gated @10): weekly volume, consistency, est. 1RM trend,
      muscle balance (push:pull, upper:lower) + top muscle groups — pure functions +
      charts behind a locked/progress screen. *(you are here)*
- [x] **Step 9** — Coaching rules (gated @20): progressive overload, plateau detection,
      deload advice, exercise substitution — deterministic, each with a plain-English
      reason. *(you are here)*
- [x] **Step 10** — ML predictions (gated @30): progression rate, next-PR-date forecast,
      bodyweight-trend forecast — on-device linear-regression, explainable. *(you are here)*
- [x] **Step 11** — Data export/import: dump the whole DB to a JSON backup file
      (download/share) and restore from it (full replace).

All 11 steps complete. Unlock thresholds are at the production values
(0 / 10 / 20 / 30). The `kDebugMode`-only "Seed coaching demo" dev button never
ships in a release build.
