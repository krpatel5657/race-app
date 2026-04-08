-- Race Prep initial schema
-- Migration: 0001_initial_schema
-- Rollback: see comments at end of file

-- ─────────────────────────────────────────────
-- Extensions
-- ─────────────────────────────────────────────
create extension if not exists "uuid-ossp";

-- ─────────────────────────────────────────────
-- Enums
-- ─────────────────────────────────────────────
create type experience_level as enum ('beginner', 'intermediate', 'advanced');
create type race_type as enum ('5k', '10k', 'half_marathon', 'marathon', 'custom');
create type goal_type as enum ('finish', 'finish_time', 'pace_target', 'streak');
create type priority_level as enum ('conservative', 'balanced', 'aggressive');
create type feasibility_label as enum ('green', 'yellow', 'red');
create type plan_status as enum ('active', 'completed', 'archived');
create type week_focus as enum ('base', 'build', 'peak', 'taper', 'cutback');
create type workout_type as enum ('easy', 'long', 'tempo', 'intervals', 'recovery', 'rest', 'cross_training', 'strength');
create type cue_type as enum ('voice', 'haptic', 'visual', 'all');
create type coaching_style as enum ('minimal', 'supportive', 'performance', 'custom');
create type intensity_level as enum ('conservative', 'moderate', 'aggressive');
create type mileage_priority as enum ('mileage', 'speed', 'consistency', 'enjoyment');
create type badge_type as enum (
  'first_run',
  'five_streak',
  'ten_streak',
  'first_long_run',
  'plan_week_complete',
  'first_5k',
  'first_10k',
  'first_half_marathon',
  'first_marathon',
  'all_easy_runs_week'
);

-- ─────────────────────────────────────────────
-- Reference tables (shared, no RLS needed)
-- ─────────────────────────────────────────────
create table workout_type_definitions (
  id            uuid primary key default uuid_generate_v4(),
  type          workout_type not null unique,
  description   text not null,
  is_hard_effort boolean not null default false,
  counts_as_run  boolean not null default true
);

insert into workout_type_definitions (type, description, is_hard_effort, counts_as_run) values
  ('easy',         'Comfortable conversational-pace run', false, true),
  ('long',         'Extended distance run at easy effort', false, true),
  ('tempo',        'Comfortably hard sustained effort', true, true),
  ('intervals',    'Repeated hard efforts with recovery', true, true),
  ('recovery',     'Very easy run to promote recovery', false, true),
  ('rest',         'Complete rest day', false, false),
  ('cross_training','Non-running aerobic activity', false, false),
  ('strength',     'Strength and conditioning session', false, false);

create table badge_definitions (
  id          uuid primary key default uuid_generate_v4(),
  type        badge_type not null unique,
  name        text not null,
  description text not null,
  icon_name   text not null
);

insert into badge_definitions (type, name, description, icon_name) values
  ('first_run',           'First Step',        'Completed your first tracked run', 'figure.run'),
  ('five_streak',         '5-Day Streak',       'Ran 5 days in a row',             'flame'),
  ('ten_streak',          '10-Day Streak',      'Ran 10 days in a row',            'flame.fill'),
  ('first_long_run',      'Long Run Club',      'Completed your first long run',   'road.lanes'),
  ('plan_week_complete',  'Perfect Week',       'Completed every planned workout in a week', 'checkmark.seal.fill'),
  ('first_5k',            '5K Finisher',        'Completed a 5K or longer run',    'medal'),
  ('first_10k',           '10K Finisher',       'Completed a 10K or longer run',   'medal.fill'),
  ('first_half_marathon', 'Half Marathoner',    'Completed a half marathon or longer run', 'trophy'),
  ('first_marathon',      'Marathoner',         'Completed a marathon',            'trophy.fill'),
  ('all_easy_runs_week',  'Easy Does It',       'Completed all easy runs in a week at correct pace', 'tortoise.fill');

create table pace_zone_formulas (
  id          uuid primary key default uuid_generate_v4(),
  zone        int not null check (zone between 1 and 5),
  name        text not null,
  min_pct_max_hr numeric(5,2) not null,
  max_pct_max_hr numeric(5,2) not null,
  description text not null
);

insert into pace_zone_formulas (zone, name, min_pct_max_hr, max_pct_max_hr, description) values
  (1, 'Recovery',   0.00, 0.60, 'Very easy effort, active recovery'),
  (2, 'Aerobic',    0.60, 0.70, 'Comfortable aerobic base building'),
  (3, 'Tempo',      0.70, 0.80, 'Comfortably hard, marathon pace range'),
  (4, 'Threshold',  0.80, 0.90, 'Hard effort, lactate threshold'),
  (5, 'VO2max',     0.90, 1.00, 'Very hard, short intervals');

-- ─────────────────────────────────────────────
-- User-owned tables
-- ─────────────────────────────────────────────

create table runner_profiles (
  id                  uuid primary key default uuid_generate_v4(),
  user_id             uuid not null references auth.users(id) on delete cascade unique,
  age_range           text not null,
  gender              text,
  experience_level    experience_level not null,
  weekly_mileage      numeric(6,2) not null default 0,
  training_frequency  int not null default 3 check (training_frequency between 1 and 7),
  injury_history      text,
  available_days      text[] not null default '{}',
  coaching_style      coaching_style not null default 'supportive',
  onboarding_completed boolean not null default false,
  healthkit_authorized boolean not null default false,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);

create table goals (
  id                  uuid primary key default uuid_generate_v4(),
  user_id             uuid not null references auth.users(id) on delete cascade,
  race_type           race_type not null,
  goal_type           goal_type not null,
  goal_date           date not null,
  priority_level      priority_level not null default 'balanced',
  feasibility_label   feasibility_label,
  target_time_seconds int,
  custom_distance_miles numeric(6,2),
  is_active           boolean not null default true,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);

create table training_plans (
  id            uuid primary key default uuid_generate_v4(),
  goal_id       uuid not null references goals(id) on delete cascade,
  user_id       uuid not null references auth.users(id) on delete cascade,
  generated_at  timestamptz not null default now(),
  weeks_total   int not null,
  status        plan_status not null default 'active'
);

create table training_weeks (
  id               uuid primary key default uuid_generate_v4(),
  plan_id          uuid not null references training_plans(id) on delete cascade,
  user_id          uuid not null references auth.users(id) on delete cascade,
  week_number      int not null,
  focus            week_focus not null,
  planned_mileage  numeric(6,2) not null default 0,
  constraint uq_plan_week unique (plan_id, week_number)
);

create table workouts (
  id                        uuid primary key default uuid_generate_v4(),
  week_id                   uuid not null references training_weeks(id) on delete cascade,
  user_id                   uuid not null references auth.users(id) on delete cascade,
  day_of_week               int not null check (day_of_week between 1 and 7),
  workout_type              workout_type not null,
  scheduled_date            date not null,
  planned_distance_miles    numeric(6,2),
  planned_duration_seconds  int,
  planned_pace_min_secs     int,
  planned_pace_max_secs     int,
  instructions              text not null default '',
  purpose                   text not null default '',
  is_edited_by_user         boolean not null default false,
  is_completed              boolean not null default false,
  created_at                timestamptz not null default now(),
  updated_at                timestamptz not null default now()
);

create table completed_runs (
  id                       uuid primary key default uuid_generate_v4(),
  user_id                  uuid not null references auth.users(id) on delete cascade,
  workout_id               uuid references workouts(id) on delete set null,
  started_at               timestamptz not null,
  ended_at                 timestamptz not null,
  actual_distance_miles    numeric(8,4) not null,
  actual_duration_seconds  int not null,
  avg_pace_secs_per_mile   numeric(8,2) not null,
  calories                 numeric(8,2),
  route_polyline           text,
  splits_json              jsonb,
  healthkit_uuid           text unique,
  is_synced                boolean not null default false,
  created_at               timestamptz not null default now()
);

create table coaching_preferences (
  id                    uuid primary key default uuid_generate_v4(),
  user_id               uuid not null references auth.users(id) on delete cascade unique,
  alert_too_fast        boolean not null default true,
  alert_too_slow        boolean not null default true,
  alert_splits          boolean not null default true,
  alert_intervals       boolean not null default true,
  alert_distance_markers boolean not null default false,
  alert_hr_zones        boolean not null default false,
  cue_type              cue_type not null default 'voice',
  coaching_style        coaching_style not null default 'supportive',
  cue_frequency_seconds int not null default 30,
  custom_rules_json     jsonb,
  updated_at            timestamptz not null default now()
);

create table plan_preferences (
  id                   uuid primary key default uuid_generate_v4(),
  user_id              uuid not null references auth.users(id) on delete cascade unique,
  intensity            intensity_level not null default 'moderate',
  mileage_priority     mileage_priority not null default 'consistency',
  auto_adjust_on_miss  boolean not null default true,
  preferred_weekdays   text[] not null default '{}',
  updated_at           timestamptz not null default now()
);

create table notification_preferences (
  id                         uuid primary key default uuid_generate_v4(),
  user_id                    uuid not null references auth.users(id) on delete cascade unique,
  pre_run_reminder_minutes   int not null default 30,
  post_run_prompt            boolean not null default true,
  weekly_recap_day           int not null default 1 check (weekly_recap_day between 1 and 7),
  achievement_alerts         boolean not null default true,
  updated_at                 timestamptz not null default now()
);

create table achievements (
  id            uuid primary key default uuid_generate_v4(),
  user_id       uuid not null references auth.users(id) on delete cascade,
  badge_type    badge_type not null,
  earned_at     timestamptz not null default now(),
  metadata_json jsonb,
  constraint uq_user_badge unique (user_id, badge_type)
);

-- ─────────────────────────────────────────────
-- Indexes
-- ─────────────────────────────────────────────
create index idx_goals_user_id on goals(user_id);
create index idx_goals_is_active on goals(user_id, is_active);
create index idx_training_plans_goal_id on training_plans(goal_id);
create index idx_training_weeks_plan_id on training_weeks(plan_id);
create index idx_workouts_week_id on workouts(week_id);
create index idx_workouts_scheduled_date on workouts(user_id, scheduled_date);
create index idx_completed_runs_user_id on completed_runs(user_id);
create index idx_completed_runs_started_at on completed_runs(user_id, started_at);
create index idx_achievements_user_id on achievements(user_id);

-- ─────────────────────────────────────────────
-- Row Level Security
-- ─────────────────────────────────────────────
alter table runner_profiles        enable row level security;
alter table goals                  enable row level security;
alter table training_plans         enable row level security;
alter table training_weeks         enable row level security;
alter table workouts               enable row level security;
alter table completed_runs         enable row level security;
alter table coaching_preferences   enable row level security;
alter table plan_preferences       enable row level security;
alter table notification_preferences enable row level security;
alter table achievements           enable row level security;

-- User can only access their own rows
create policy "users_own_runner_profiles"        on runner_profiles        for all using (auth.uid() = user_id);
create policy "users_own_goals"                  on goals                  for all using (auth.uid() = user_id);
create policy "users_own_training_plans"         on training_plans         for all using (auth.uid() = user_id);
create policy "users_own_training_weeks"         on training_weeks         for all using (auth.uid() = user_id);
create policy "users_own_workouts"               on workouts               for all using (auth.uid() = user_id);
create policy "users_own_completed_runs"         on completed_runs         for all using (auth.uid() = user_id);
create policy "users_own_coaching_preferences"   on coaching_preferences   for all using (auth.uid() = user_id);
create policy "users_own_plan_preferences"       on plan_preferences       for all using (auth.uid() = user_id);
create policy "users_own_notification_prefs"     on notification_preferences for all using (auth.uid() = user_id);
create policy "users_own_achievements"           on achievements           for all using (auth.uid() = user_id);

-- ─────────────────────────────────────────────
-- Updated_at trigger
-- ─────────────────────────────────────────────
create or replace function update_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end;
$$;

create trigger trg_runner_profiles_updated_at     before update on runner_profiles     for each row execute function update_updated_at();
create trigger trg_goals_updated_at               before update on goals               for each row execute function update_updated_at();
create trigger trg_workouts_updated_at            before update on workouts            for each row execute function update_updated_at();
create trigger trg_coaching_prefs_updated_at      before update on coaching_preferences for each row execute function update_updated_at();
create trigger trg_plan_prefs_updated_at          before update on plan_preferences    for each row execute function update_updated_at();
create trigger trg_notification_prefs_updated_at  before update on notification_preferences for each row execute function update_updated_at();

-- ─────────────────────────────────────────────
-- Rollback (run manually if needed):
-- drop schema public cascade; create schema public;
-- ─────────────────────────────────────────────
