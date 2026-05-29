import Foundation
import SwiftData

@Model
final class Tag: Identifiable {
    @Attribute(.unique) var id: UUID
    var name: String
    var colorHex: String
    @Relationship(inverse: \Restaurant.tags) var restaurants: [Restaurant] = []

    init(name: String, colorHex: String = "6366F1") {
        self.id = UUID()
        self.name = name
        self.colorHex = colorHex
    }
}
