import SwiftData

enum ResoDeckPersistence {
    static func makeContainer() throws -> ModelContainer {
        let schema = Schema([
            TrackableItemEntity.self,
            ChallengeBrief.self,
            ExpenseEntity.self
        ])
        let configuration = ModelConfiguration(
            "ResoDeck",
            schema: schema,
            groupContainer: .none,
            cloudKitDatabase: .none
        )
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
