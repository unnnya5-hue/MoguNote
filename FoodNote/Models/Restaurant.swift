import CoreLocation
import Foundation
import SwiftData

@Model
final class Restaurant: Identifiable {
    @Attribute(.unique) var id: UUID
    var name: String
    var nameKana: String?
    var address: String
    var latitude: Double
    var longitude: Double
    var statusRaw: String
    var isPinnedToRevisit: Bool
    var phoneNumber: String?
    var websiteURL: String?
    var priceRangeMin: Int?
    var priceRangeMax: Int?
    var openingHoursMemo: String?
    var memoNote: String?
    var createdAt: Date
    var updatedAt: Date

    @Relationship(deleteRule: .cascade, inverse: \Visit.restaurant)
    var visits: [Visit] = []

    @Relationship var category: Category?
    @Relationship var tags: [Tag] = []

    init(
        name: String,
        address: String,
        latitude: Double,
        longitude: Double,
        status: VisitStatus = .wantToGo
    ) {
        self.id = UUID()
        self.name = name
        self.address = address
        self.latitude = latitude
        self.longitude = longitude
        self.statusRaw = status.rawValue
        self.isPinnedToRevisit = false
        self.createdAt = Date()
        self.updatedAt = Date()
    }

    var status: VisitStatus {
        get { VisitStatus(rawValue: statusRaw) ?? .wantToGo }
        set {
            statusRaw = newValue.rawValue
            updatedAt = Date()
        }
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var latestVisit: Visit? {
        visits.sorted { $0.visitedAt > $1.visitedAt }.first
    }

    var averageRating: Double? {
        let ratings = visits.compactMap(\.rating)
        guard ratings.isEmpty == false else { return nil }
        return Double(ratings.reduce(0, +)) / Double(ratings.count)
    }
}

enum VisitStatus: String, Codable, CaseIterable, Identifiable {
    case wantToGo = "want_to_go"
    case visited = "visited"
    case revisit = "revisit"
    case notMyTaste = "not_my_taste"
    case closed = "closed"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .wantToGo: "行きたい"
        case .visited: "行った"
        case .revisit: "再訪したい"
        case .notMyTaste: "合わなかった"
        case .closed: "閉店"
        }
    }

    var colorHex: String {
        switch self {
        case .wantToGo: "F59E0B"
        case .visited: "3B82F6"
        case .revisit: "EC4899"
        case .notMyTaste: "9CA3AF"
        case .closed: "1F2937"
        }
    }

    var symbolName: String {
        switch self {
        case .wantToGo: "bookmark.fill"
        case .visited: "checkmark.circle.fill"
        case .revisit: "star.fill"
        case .notMyTaste: "hand.thumbsdown.fill"
        case .closed: "xmark.octagon.fill"
        }
    }
}
