import Foundation
import SwiftData

@Model
final class Photo: Identifiable {
    @Attribute(.unique) var id: UUID
    @Attribute(.externalStorage) var imageData: Data
    var caption: String?
    var orderIndex: Int
    @Relationship var visit: Visit?

    init(imageData: Data, orderIndex: Int = 0) {
        self.id = UUID()
        self.imageData = imageData
        self.orderIndex = orderIndex
    }
}
