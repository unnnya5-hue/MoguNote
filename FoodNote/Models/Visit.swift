import Foundation
import SwiftData

@Model
final class Visit: Identifiable {
    @Attribute(.unique) var id: UUID
    var visitedAt: Date
    var body: String
    var dishesText: String?
    var spentYen: Int?
    var rating: Int?
    var companions: String?
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \Photo.visit)
    var photos: [Photo] = []

    @Relationship var restaurant: Restaurant?

    init(visitedAt: Date = Date(), body: String = "") {
        self.id = UUID()
        self.visitedAt = visitedAt
        self.body = body
        self.createdAt = Date()
    }
}
