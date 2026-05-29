import MapKit
import SwiftUI

struct RestaurantSearchView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var searchService = RestaurantSearchService()
    @StateObject private var locationService = LocationService()
    private let initialRegion: MKCoordinateRegion?
    private let autoSearchOnAppear: Bool
    @State private var query: String
    @State private var selectedResult: RestaurantSearchResult?
    @State private var isShowingManualForm = false
    @State private var isWaitingForNearbySearch = false
    @State private var didRunInitialSearch = false

    private static let defaultRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 35.681236, longitude: 139.767125),
        span: MKCoordinateSpan(latitudeDelta: 0.18, longitudeDelta: 0.18)
    )

    init(
        initialRegion: MKCoordinateRegion? = nil,
        initialQuery: String = "",
        autoSearchOnAppear: Bool = false
    ) {
        self.initialRegion = initialRegion
        self.autoSearchOnAppear = autoSearchOnAppear
        _query = State(initialValue: initialQuery)
    }

    var body: some View {
        List {
            Section {
                HStack {
                    TextField("店名、駅名、ジャンル、郵便番号", text: $query)
                        .textInputAutocapitalization(.never)
                        .submitLabel(.search)
                        .onSubmit { runSearch() }
                    Button {
                        runSearch()
                    } label: {
                        Image(systemName: "magnifyingglass")
                    }
                    .disabled(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                Button {
                    runNearbySearch()
                } label: {
                    Label("現在地の近くから探す", systemImage: "location.fill")
                }

                Button {
                    isShowingManualForm = true
                } label: {
                    Label("手動で追加", systemImage: "square.and.pencil")
                }
            }

            if searchService.isLoading {
                ProgressView("検索中")
            }

            if let errorMessage = searchService.errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.secondary)
            }

            if let errorMessage = locationService.errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.secondary)
            }

            Section("検索結果") {
                ForEach(searchService.results) { result in
                    Button {
                        selectedResult = result
                    } label: {
                        RestaurantSearchResultRow(result: result)
                    }
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("閉じる") {
                    dismiss()
                }
            }
        }
        .sheet(item: $selectedResult) { result in
            NavigationStack {
                RestaurantFormView(prefill: result)
            }
        }
        .sheet(isPresented: $isShowingManualForm) {
            NavigationStack {
                RestaurantFormView(prefill: nil)
            }
        }
        .task {
            guard autoSearchOnAppear, didRunInitialSearch == false else { return }
            didRunInitialSearch = true
            runSearch()
        }
        .onReceive(locationService.$coordinate.compactMap { $0 }) { coordinate in
            guard isWaitingForNearbySearch else { return }
            isWaitingForNearbySearch = false
            Task {
                await searchService.searchNearby(near: coordinate, query: query)
            }
        }
        .safeAreaInset(edge: .bottom) {
            AdBanner(adUnitId: AdUnitIds.banner)
        }
    }

    private func runSearch() {
        Task {
            await searchService.search(query: query, near: initialRegion ?? Self.defaultRegion)
        }
    }

    private func runNearbySearch() {
        if let coordinate = locationService.coordinate {
            Task {
                await searchService.searchNearby(near: coordinate, query: query)
            }
            return
        }

        isWaitingForNearbySearch = true
        locationService.requestCurrentLocation()
    }
}

private struct RestaurantSearchResultRow: View {
    let result: RestaurantSearchResult

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(result.name)
                .font(.headline)
            Text(result.address)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let distanceText = result.distanceText {
                Label(distanceText, systemImage: "location")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
