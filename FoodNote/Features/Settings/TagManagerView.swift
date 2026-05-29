import SwiftData
import SwiftUI

struct TagManagerView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Tag.name) private var tags: [Tag]
    @Query(sort: \Category.name) private var categories: [Category]
    @State private var newTagName = ""
    @State private var newCategoryName = ""

    var body: some View {
        List {
            Section("タグ") {
                HStack {
                    TextField("新しいタグ", text: $newTagName)
                    Button {
                        addTag()
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                    .disabled(newTagName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                ForEach(tags) { tag in
                    Label(tag.name, systemImage: "tag.fill")
                        .foregroundStyle(Color(hex: tag.colorHex))
                }
                .onDelete { indexes in
                    indexes.map { tags[$0] }.forEach(modelContext.delete)
                }
            }

            Section("カテゴリ") {
                HStack {
                    TextField("新しいカテゴリ", text: $newCategoryName)
                    Button {
                        addCategory()
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                    .disabled(newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                ForEach(categories) { category in
                    Label(category.name, systemImage: category.sfSymbolName)
                }
                .onDelete { indexes in
                    indexes.map { categories[$0] }.forEach(modelContext.delete)
                }
            }
        }
        .navigationTitle("タグ・カテゴリ")
    }

    private func addTag() {
        let tag = Tag(name: newTagName.trimmingCharacters(in: .whitespacesAndNewlines))
        modelContext.insert(tag)
        newTagName = ""
    }

    private func addCategory() {
        let category = Category(
            name: newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines),
            sfSymbolName: "fork.knife"
        )
        modelContext.insert(category)
        newCategoryName = ""
    }
}
