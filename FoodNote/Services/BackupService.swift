import Foundation
import SwiftData

struct ExportPayload: Codable {
    let version: Int
    let exportedAt: Date
    let restaurants: [RestaurantDTO]
    let categories: [CategoryDTO]
    let tags: [TagDTO]
}

struct RestaurantDTO: Codable {
    let id: UUID
    let name: String
    let nameKana: String?
    let address: String
    let latitude: Double
    let longitude: Double
    let statusRaw: String
    let isPinnedToRevisit: Bool
    let phoneNumber: String?
    let websiteURL: String?
    let priceRangeMin: Int?
    let priceRangeMax: Int?
    let openingHoursMemo: String?
    let memoNote: String?
    let createdAt: Date
    let updatedAt: Date
    let categoryId: UUID?
    let tagIds: [UUID]
    let visits: [VisitDTO]

    init(_ restaurant: Restaurant) {
        id = restaurant.id
        name = restaurant.name
        nameKana = restaurant.nameKana
        address = restaurant.address
        latitude = restaurant.latitude
        longitude = restaurant.longitude
        statusRaw = restaurant.statusRaw
        isPinnedToRevisit = restaurant.isPinnedToRevisit
        phoneNumber = restaurant.phoneNumber
        websiteURL = restaurant.websiteURL
        priceRangeMin = restaurant.priceRangeMin
        priceRangeMax = restaurant.priceRangeMax
        openingHoursMemo = restaurant.openingHoursMemo
        memoNote = restaurant.memoNote
        createdAt = restaurant.createdAt
        updatedAt = restaurant.updatedAt
        categoryId = restaurant.category?.id
        tagIds = restaurant.tags.map(\.id)
        visits = restaurant.visits.map(VisitDTO.init)
    }
}

struct VisitDTO: Codable {
    let id: UUID
    let visitedAt: Date
    let body: String
    let dishesText: String?
    let spentYen: Int?
    let rating: Int?
    let companions: String?
    let createdAt: Date
    let photos: [PhotoDTO]

    init(_ visit: Visit) {
        id = visit.id
        visitedAt = visit.visitedAt
        body = visit.body
        dishesText = visit.dishesText
        spentYen = visit.spentYen
        rating = visit.rating
        companions = visit.companions
        createdAt = visit.createdAt
        photos = visit.photos.sorted { $0.orderIndex < $1.orderIndex }.map(PhotoDTO.init)
    }
}

struct PhotoDTO: Codable {
    let id: UUID
    let imageData: Data
    let caption: String?
    let orderIndex: Int

    init(_ photo: Photo) {
        id = photo.id
        imageData = photo.imageData
        caption = photo.caption
        orderIndex = photo.orderIndex
    }
}

struct TagDTO: Codable {
    let id: UUID
    let name: String
    let colorHex: String

    init(_ tag: Tag) {
        id = tag.id
        name = tag.name
        colorHex = tag.colorHex
    }
}

struct CategoryDTO: Codable {
    let id: UUID
    let name: String
    let sfSymbolName: String

    init(_ category: Category) {
        id = category.id
        name = category.name
        sfSymbolName = category.sfSymbolName
    }
}

@MainActor
final class BackupService {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func exportJSON() throws -> URL {
        let restaurants = try context.fetch(FetchDescriptor<Restaurant>())
        let categories = try context.fetch(FetchDescriptor<Category>())
        let tags = try context.fetch(FetchDescriptor<Tag>())
        let payload = ExportPayload(
            version: 1,
            exportedAt: Date(),
            restaurants: restaurants.map(RestaurantDTO.init),
            categories: categories.map(CategoryDTO.init),
            tags: tags.map(TagDTO.init)
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(payload)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("foodnote_\(Int(Date().timeIntervalSince1970)).json")
        try data.write(to: url, options: .atomic)
        return url
    }

    func importJSON(from url: URL) throws {
        let didStartAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let payload = try decoder.decode(ExportPayload.self, from: data)

        let existingRestaurants = try context.fetch(FetchDescriptor<Restaurant>())
        var restaurantIds = Set(existingRestaurants.map(\.id))

        let existingCategories = try context.fetch(FetchDescriptor<Category>())
        var categoriesById = Dictionary(uniqueKeysWithValues: existingCategories.map { ($0.id, $0) })

        let existingTags = try context.fetch(FetchDescriptor<Tag>())
        var tagsById = Dictionary(uniqueKeysWithValues: existingTags.map { ($0.id, $0) })

        for dto in payload.categories where categoriesById[dto.id] == nil {
            let category = Category(name: dto.name, sfSymbolName: dto.sfSymbolName)
            category.id = dto.id
            context.insert(category)
            categoriesById[dto.id] = category
        }

        for dto in payload.tags where tagsById[dto.id] == nil {
            let tag = Tag(name: dto.name, colorHex: dto.colorHex)
            tag.id = dto.id
            context.insert(tag)
            tagsById[dto.id] = tag
        }

        for dto in payload.restaurants where restaurantIds.contains(dto.id) == false {
            let restaurant = Restaurant(
                name: dto.name,
                address: dto.address,
                latitude: dto.latitude,
                longitude: dto.longitude,
                status: VisitStatus(rawValue: dto.statusRaw) ?? .wantToGo
            )
            restaurant.id = dto.id
            restaurant.nameKana = dto.nameKana
            restaurant.isPinnedToRevisit = dto.isPinnedToRevisit
            restaurant.phoneNumber = dto.phoneNumber
            restaurant.websiteURL = dto.websiteURL
            restaurant.priceRangeMin = dto.priceRangeMin
            restaurant.priceRangeMax = dto.priceRangeMax
            restaurant.openingHoursMemo = dto.openingHoursMemo
            restaurant.memoNote = dto.memoNote
            restaurant.createdAt = dto.createdAt
            restaurant.updatedAt = dto.updatedAt
            restaurant.category = dto.categoryId.flatMap { categoriesById[$0] }
            restaurant.tags = dto.tagIds.compactMap { tagsById[$0] }

            context.insert(restaurant)
            restaurantIds.insert(dto.id)

            for visitDTO in dto.visits {
                let visit = Visit(visitedAt: visitDTO.visitedAt, body: visitDTO.body)
                visit.id = visitDTO.id
                visit.dishesText = visitDTO.dishesText
                visit.spentYen = visitDTO.spentYen
                visit.rating = visitDTO.rating
                visit.companions = visitDTO.companions
                visit.createdAt = visitDTO.createdAt
                visit.restaurant = restaurant
                context.insert(visit)

                for photoDTO in visitDTO.photos {
                    let photo = Photo(imageData: photoDTO.imageData, orderIndex: photoDTO.orderIndex)
                    photo.id = photoDTO.id
                    photo.caption = photoDTO.caption
                    photo.visit = visit
                    context.insert(photo)
                }
            }
        }

        try context.save()
    }
}
