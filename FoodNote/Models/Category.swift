import Foundation
import SwiftData

@Model
final class Category: Identifiable {
    @Attribute(.unique) var id: UUID
    var name: String
    var sfSymbolName: String
    @Relationship(inverse: \Restaurant.category) var restaurants: [Restaurant] = []

    init(name: String, sfSymbolName: String) {
        self.id = UUID()
        self.name = name
        self.sfSymbolName = sfSymbolName
    }
}
