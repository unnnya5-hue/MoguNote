import CoreLocation
import Foundation
import MapKit

@MainActor
final class RestaurantSearchService: ObservableObject {
    @Published var results: [RestaurantSearchResult] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    private var currentSearch: MKLocalSearch?
    private let foodPointOfInterestFilter = MKPointOfInterestFilter(
        including: [.restaurant, .cafe, .bakery, .winery, .nightlife, .foodMarket]
    )

    func search(
        query: String,
        near region: MKCoordinateRegion?,
        origin: CLLocationCoordinate2D? = nil,
        limitingTo radiusMeters: CLLocationDistance? = nil
    ) async {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedQuery.isEmpty == false else {
            results = []
            return
        }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        let request = MKLocalSearch.Request()
        let searchContext = await makeSearchContext(query: trimmedQuery, fallbackRegion: region)

        guard let searchContext else {
            results = []
            errorMessage = "郵便番号の場所を見つけられませんでした。"
            return
        }

        request.naturalLanguageQuery = searchContext.query
        request.resultTypes = .pointOfInterest
        request.pointOfInterestFilter = foodPointOfInterestFilter
        if let region = searchContext.region {
            request.region = region
        }

        currentSearch?.cancel()
        let search = MKLocalSearch(request: request)
        currentSearch = search

        do {
            let response = try await search.start()
            let distanceOrigin = origin ?? searchContext.distanceOrigin
            results = restaurantResults(
                from: response.mapItems,
                origin: distanceOrigin,
                limitingTo: radiusMeters
            )
        } catch is CancellationError {
            results = []
        } catch {
            results = []
            errorMessage = "検索に失敗しました。時間をおいてもう一度試してください。"
        }
    }

    func searchNearby(near coordinate: CLLocationCoordinate2D, query: String? = nil) async {
        let region = MKCoordinateRegion(
            center: coordinate,
            latitudinalMeters: 1_800,
            longitudinalMeters: 1_800
        )
        await search(query: query?.nilIfBlank ?? "飲食店", near: region, origin: coordinate)
    }

    func searchAroundMapPoint(
        near coordinate: CLLocationCoordinate2D,
        preferredName: String? = nil
    ) async {
        let preferredName = preferredName?.nilIfBlank
        var collectedResults: [RestaurantSearchResult] = []
        var didFail = false

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            if let preferredName {
                let nameRequest = MKLocalSearch.Request()
                nameRequest.naturalLanguageQuery = preferredName
                nameRequest.resultTypes = .pointOfInterest
                nameRequest.region = MKCoordinateRegion(
                    center: coordinate,
                    latitudinalMeters: 700,
                    longitudinalMeters: 700
                )

                do {
                    let mapItems = try await mapItems(for: nameRequest)
                    collectedResults += restaurantResults(
                        from: mapItems,
                        origin: coordinate,
                        limitingTo: 700
                    )
                } catch is CancellationError {
                    throw CancellationError()
                } catch {
                    didFail = true
                }
            }

            let nearbyPointRequest = MKLocalPointsOfInterestRequest(center: coordinate, radius: 250)
            nearbyPointRequest.pointOfInterestFilter = foodPointOfInterestFilter
            do {
                let mapItems = try await mapItems(for: nearbyPointRequest)
                collectedResults += restaurantResults(
                    from: mapItems,
                    origin: coordinate,
                    limitingTo: 300
                )
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                didFail = true
            }

            let restaurantRequest = MKLocalSearch.Request()
            restaurantRequest.naturalLanguageQuery = "飲食店"
            restaurantRequest.resultTypes = .pointOfInterest
            restaurantRequest.pointOfInterestFilter = foodPointOfInterestFilter
            restaurantRequest.region = MKCoordinateRegion(
                center: coordinate,
                latitudinalMeters: 1_800,
                longitudinalMeters: 1_800
            )
            do {
                let mapItems = try await mapItems(for: restaurantRequest)
                collectedResults += restaurantResults(from: mapItems, origin: coordinate)
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                didFail = true
            }

            results = rankedResults(
                collectedResults,
                preferredName: preferredName,
                selectedCoordinate: coordinate
            )
            if didFail, results.isEmpty {
                errorMessage = "周辺検索に失敗しました。時間をおいてもう一度試してください。"
            }
        } catch is CancellationError {
            results = []
        } catch {
            results = []
            errorMessage = "周辺検索に失敗しました。時間をおいてもう一度試してください。"
        }
    }

    private func makeSearchContext(query: String, fallbackRegion: MKCoordinateRegion?) async -> SearchContext? {
        guard let postalCode = postalCode(in: query) else {
            return SearchContext(query: query, region: fallbackRegion, distanceOrigin: fallbackRegion?.center)
        }

        guard let postalRegion = await region(forPostalCode: postalCode) else {
            return nil
        }

        let queryWithoutPostalCode = query
            .replacingOccurrences(of: postalCode, with: "")
            .replacingOccurrences(of: postalCode.replacingOccurrences(of: "-", with: ""), with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return SearchContext(
            query: queryWithoutPostalCode.nilIfBlank ?? "飲食店",
            region: postalRegion,
            distanceOrigin: postalRegion.center
        )
    }

    private func postalCode(in query: String) -> String? {
        let pattern = #"(?<!\d)\d{3}-?\d{4}(?!\d)"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(
                in: query,
                range: NSRange(query.startIndex..., in: query)
              ),
              let range = Range(match.range, in: query) else {
            return nil
        }

        let digits = query[range].filter(\.isNumber)
        guard digits.count == 7 else { return nil }
        let split = digits.index(digits.startIndex, offsetBy: 3)
        return "\(digits[..<split])-\(digits[split...])"
    }

    private func region(forPostalCode postalCode: String) async -> MKCoordinateRegion? {
        do {
            let placemarks = try await CLGeocoder().geocodeAddressString("〒\(postalCode) 日本")
            guard let coordinate = placemarks.first?.location?.coordinate else { return nil }
            return MKCoordinateRegion(
                center: coordinate,
                latitudinalMeters: 1_800,
                longitudinalMeters: 1_800
            )
        } catch {
            return nil
        }
    }

    private func restaurantResults(
        from mapItems: [MKMapItem],
        origin: CLLocationCoordinate2D?,
        limitingTo radiusMeters: CLLocationDistance? = nil
    ) -> [RestaurantSearchResult] {
        let originLocation = origin.map {
            CLLocation(latitude: $0.latitude, longitude: $0.longitude)
        }

        return mapItems.compactMap { item in
            let coordinate = item.placemark.coordinate
            let distanceMeters = originLocation?.distance(
                from: CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
            )

            if let radiusMeters, let distanceMeters, distanceMeters > radiusMeters {
                return nil
            }

            guard let name = (item.name ?? item.placemark.name)?.nilIfBlank else {
                return nil
            }

            return RestaurantSearchResult(
                name: name,
                address: item.placemark.title ?? "",
                latitude: coordinate.latitude,
                longitude: coordinate.longitude,
                phoneNumber: item.phoneNumber,
                websiteURL: item.url?.absoluteString,
                pointOfInterestCategory: item.pointOfInterestCategory?.rawValue,
                distanceMeters: distanceMeters
            )
        }
        .sorted { ($0.distanceMeters ?? .greatestFiniteMagnitude) < ($1.distanceMeters ?? .greatestFiniteMagnitude) }
    }

    private func mapItems(for request: MKLocalSearch.Request) async throws -> [MKMapItem] {
        currentSearch?.cancel()
        let search = MKLocalSearch(request: request)
        currentSearch = search
        let response = try await search.start()
        return response.mapItems
    }

    private func mapItems(for request: MKLocalPointsOfInterestRequest) async throws -> [MKMapItem] {
        currentSearch?.cancel()
        let search = MKLocalSearch(request: request)
        currentSearch = search
        let response = try await search.start()
        return response.mapItems
    }

    private func rankedResults(
        _ results: [RestaurantSearchResult],
        preferredName: String?,
        selectedCoordinate: CLLocationCoordinate2D
    ) -> [RestaurantSearchResult] {
        var rankedResults = deduplicatedResults(results).sorted { lhs, rhs in
            let lhsPreferred = isNameMatch(lhs.name, preferredName: preferredName)
            let rhsPreferred = isNameMatch(rhs.name, preferredName: preferredName)
            if lhsPreferred != rhsPreferred {
                return lhsPreferred
            }

            return (lhs.distanceMeters ?? .greatestFiniteMagnitude) <
                (rhs.distanceMeters ?? .greatestFiniteMagnitude)
        }

        if let preferredName,
           rankedResults.contains(where: { isNameMatch($0.name, preferredName: preferredName) }) == false {
            rankedResults.insert(
                RestaurantSearchResult(
                    name: preferredName,
                    address: "地図上で選択した地点",
                    latitude: selectedCoordinate.latitude,
                    longitude: selectedCoordinate.longitude,
                    phoneNumber: nil,
                    websiteURL: nil,
                    pointOfInterestCategory: nil,
                    distanceMeters: 0
                ),
                at: 0
            )
        }

        return rankedResults
    }

    private func deduplicatedResults(_ results: [RestaurantSearchResult]) -> [RestaurantSearchResult] {
        var seenKeys = Set<String>()
        var deduplicatedResults: [RestaurantSearchResult] = []

        for result in results {
            let latitudeKey = Int((result.latitude * 10_000).rounded())
            let longitudeKey = Int((result.longitude * 10_000).rounded())
            let key = "\(normalizedName(result.name)):\(latitudeKey):\(longitudeKey)"
            guard seenKeys.insert(key).inserted else { continue }
            deduplicatedResults.append(result)
        }

        return deduplicatedResults
    }

    private func isNameMatch(_ name: String, preferredName: String?) -> Bool {
        guard let preferredName else { return false }
        let normalizedCandidate = normalizedName(name)
        let normalizedPreferred = normalizedName(preferredName)
        guard normalizedCandidate.isEmpty == false,
              normalizedPreferred.isEmpty == false else {
            return false
        }

        return normalizedCandidate.contains(normalizedPreferred) ||
            normalizedPreferred.contains(normalizedCandidate)
    }

    private func normalizedName(_ name: String) -> String {
        let foldedName = name
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
            .lowercased()

        return foldedName.unicodeScalars
            .filter {
                CharacterSet.whitespacesAndNewlines.contains($0) == false &&
                    CharacterSet.punctuationCharacters.contains($0) == false
            }
            .map(String.init)
            .joined()
    }
}

struct RestaurantSearchResult: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let address: String
    let latitude: Double
    let longitude: Double
    let phoneNumber: String?
    let websiteURL: String?
    let pointOfInterestCategory: String?
    let distanceMeters: CLLocationDistance?

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var distanceText: String? {
        guard let distanceMeters else { return nil }
        if distanceMeters >= 1_000 {
            return String(format: "%.1f km", distanceMeters / 1_000)
        }
        return "\(Int(distanceMeters.rounded())) m"
    }

    func distance(from other: RestaurantSearchResult) -> CLLocationDistance {
        CLLocation(latitude: latitude, longitude: longitude)
            .distance(from: CLLocation(latitude: other.latitude, longitude: other.longitude))
    }
}

private struct SearchContext {
    let query: String
    let region: MKCoordinateRegion?
    let distanceOrigin: CLLocationCoordinate2D?
}
