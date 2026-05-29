import SwiftData

enum FoodNoteModelContainer {
    static func make() -> ModelContainer {
        let schema = Schema([
            Restaurant.self,
            Visit.self,
            Photo.self,
            Tag.self,
            Category.self,
            AppSettings.self,
        ])
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            groupContainer: .none,
            cloudKitDatabase: .none
        )

        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Could not create SwiftData container: \(error)")
        }
    }
}
