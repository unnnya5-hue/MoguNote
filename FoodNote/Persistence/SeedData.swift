import SwiftData

@MainActor
enum SeedData {
    static let defaultCategories: [(String, String)] = [
        ("和食", "fish"),
        ("洋食", "fork.knife"),
        ("中華", "takeoutbag.and.cup.and.straw"),
        ("ラーメン", "takeoutbag.and.cup.and.straw.fill"),
        ("カフェ", "cup.and.saucer"),
        ("バー", "wineglass"),
        ("居酒屋", "mug"),
        ("ベーカリー", "birthday.cake"),
        ("スイーツ", "icecream"),
        ("ファストフード", "fork.knife.circle"),
        ("その他", "fork.knife")
    ]

    static func ensureSeedData(in context: ModelContext) async {
        do {
            let existingCategories = try context.fetch(FetchDescriptor<Category>())
            if existingCategories.isEmpty {
                defaultCategories.forEach { name, symbol in
                    context.insert(Category(name: name, sfSymbolName: symbol))
                }
            }

            let existingSettings = try context.fetch(FetchDescriptor<AppSettings>())
            if existingSettings.isEmpty {
                context.insert(AppSettings())
            }

            try context.save()
        } catch {
            assertionFailure("Seed data failed: \(error)")
        }
    }
}
