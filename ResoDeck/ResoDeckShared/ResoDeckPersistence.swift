import SwiftData

enum ResoDeckPersistence {
    static let appGroupIdentifier = "group.com.param.resodeck"
    static let cloudKitContainerIdentifier = "iCloud.com.param.resodeck"

    static func makeContainer() throws -> ModelContainer {
        let schema = Schema([
            TrackableItemEntity.self,
            ChallengeBrief.self,
            ExpenseEntity.self
        ])
        let configuration = ModelConfiguration(
            "ResoDeck",
            schema: schema,
            groupContainer: .identifier(appGroupIdentifier),
            cloudKitDatabase: .automatic
        )
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
