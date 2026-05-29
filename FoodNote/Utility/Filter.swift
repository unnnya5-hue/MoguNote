import Foundation

struct RestaurantFilter {
    var statuses: Set<VisitStatus> = []
    var categoryIds: Set<UUID> = []
    var tagIds: Set<UUID> = []
    var dateRange: ClosedRange<Date>?
    var query: String = ""
    var revisitOnly: Bool = false
}

extension Restaurant {
    func matches(_ filter: RestaurantFilter) -> Bool {
        if filter.statuses.isEmpty == false, filter.statuses.contains(status) == false {
            return false
        }

        if filter.categoryIds.isEmpty == false {
            guard let category, filter.categoryIds.contains(category.id) else { return false }
        }

        if filter.tagIds.isEmpty == false,
           tags.contains(where: { filter.tagIds.contains($0.id) }) == false {
            return false
        }

        if filter.revisitOnly, isPinnedToRevisit == false {
            return false
        }

        if let dateRange = filter.dateRange {
            let hasVisitInRange = visits.contains { dateRange.contains($0.visitedAt) }
            if hasVisitInRange == false { return false }
        }

        let normalizedQuery = filter.query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if normalizedQuery.isEmpty == false {
            let hitsText = name.lowercased().contains(normalizedQuery)
                || address.lowercased().contains(normalizedQuery)
                || (nameKana?.lowercased().contains(normalizedQuery) ?? false)
                || (memoNote?.lowercased().contains(normalizedQuery) ?? false)
                || tags.contains { $0.name.lowercased().contains(normalizedQuery) }
            if hitsText == false { return false }
        }

        return true
    }
}
