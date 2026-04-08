import SwiftData

/// VersionedSchema and migration plan for Race Prep.
/// Set up from day 1 so schema evolution never crashes existing installs.
enum RacePrepSchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] = [
        RunnerProfileModel.self,
        GoalModel.self,
        TrainingPlanModel.self,
        TrainingWeekModel.self,
        WorkoutModel.self,
        CompletedRunModel.self,
        CoachingPreferencesModel.self,
        PlanPreferencesModel.self,
        NotificationPreferencesModel.self,
        AchievementModel.self,
        SyncQueueItemModel.self,
    ]
}

enum RacePrepMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] = [RacePrepSchemaV1.self]
    /// Add MigrationStage entries here for each future schema version.
    static var stages: [MigrationStage] = []
}
