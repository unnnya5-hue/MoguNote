import MapKit
import SwiftData
import SwiftUI
import UIKit

struct MapHomeView: View {
    @Query(sort: \Restaurant.updatedAt, order: .reverse) private var restaurants: [Restaurant]
    @State private var mapRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 35.681236, longitude: 139.767125),
        span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
    )
    @State private var selectedStatuses: Set<VisitStatus> = Set(VisitStatus.allCases)
    @State private var selectedRestaurant: Restaurant?
    @State private var selectedSearchResult: RestaurantSearchResult?
    @State private var mapSearchAnchor: MapSearchAnchor?
    @State private var isShowingAdd = false
    @State private var addSearchRegion: MKCoordinateRegion?
    @State private var shouldAutoSearchNearby = false
    @State private var isWaitingForCurrentLocationSearch = false
    @State private var didRequestInitialLocation = false
    @State private var didCenterOnInitialLocation = false
    @StateObject private var locationService = LocationService()
    @StateObject private var mapSearchService = RestaurantSearchService()

    private var visiblePins: [Restaurant] {
        restaurants.filter { selectedStatuses.contains($0.status) }
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            RestaurantMKMapView(
                region: $mapRegion,
                restaurants: visiblePins,
                searchResults: mapSearchService.results,
                searchAnchor: mapSearchAnchor,
                onSelectRestaurant: { selectedRestaurant = $0 },
                onSelectSearchResult: { selectedSearchResult = $0 },
                onSelectMapPoint: searchAroundMapPoint
            )
            .ignoresSafeArea(edges: .top)
            .overlay(alignment: .top) {
                StatusFilterBar(selected: $selectedStatuses)
                    .padding(.top, 8)
            }
            .overlay(alignment: .bottom) {
                if mapSearchAnchor != nil || mapSearchService.isLoading || mapSearchService.errorMessage != nil {
                    MapTapSearchPanel(
                        anchor: mapSearchAnchor,
                        results: mapSearchService.results,
                        isLoading: mapSearchService.isLoading,
                        errorMessage: mapSearchService.errorMessage,
                        onSelect: { selectedSearchResult = $0 },
                        onClose: clearMapSearch
                    )
                    .padding(.horizontal, 16)
                    .padding(.bottom, 92)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Button {
                    searchNearCurrentLocation()
                } label: {
                    Label("現在地から探す", systemImage: "location.fill")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(.thinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)

                if let errorMessage = locationService.errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)

            Button {
                addSearchRegion = nil
                shouldAutoSearchNearby = false
                isShowingAdd = true
            } label: {
                Image(systemName: "plus")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 58, height: 58)
                    .background(Color.accentColor, in: Circle())
                    .shadow(color: .black.opacity(0.28), radius: 8, y: 4)
                    .padding()
            }
            .accessibilityLabel("店舗を追加")
        }
        .navigationTitle("マップ")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedRestaurant) { restaurant in
            NavigationStack {
                RestaurantDetailView(restaurant: restaurant)
            }
        }
        .sheet(item: $selectedSearchResult) { result in
            NavigationStack {
                RestaurantFormView(prefill: result)
            }
        }
        .sheet(isPresented: $isShowingAdd) {
            NavigationStack {
                AddRestaurantView(
                    initialRegion: addSearchRegion,
                    initialQuery: shouldAutoSearchNearby ? "飲食店" : "",
                    autoSearchOnAppear: shouldAutoSearchNearby
                )
            }
        }
        .onReceive(locationService.$coordinate.compactMap { $0 }) { coordinate in
            if isWaitingForCurrentLocationSearch {
                isWaitingForCurrentLocationSearch = false
                openNearbySearch(from: coordinate)
                return
            }

            centerOnInitialLocation(coordinate)
        }
        .onAppear {
            requestInitialLocationIfNeeded()
        }
        .safeAreaInset(edge: .bottom) {
            AdBanner(adUnitId: AdUnitIds.map)
        }
    }

    private func searchNearCurrentLocation() {
        if let coordinate = locationService.coordinate {
            openNearbySearch(from: coordinate)
            return
        }

        isWaitingForCurrentLocationSearch = true
        locationService.requestCurrentLocation()
    }

    private func openNearbySearch(from coordinate: CLLocationCoordinate2D) {
        let region = MKCoordinateRegion(
            center: coordinate,
            latitudinalMeters: 1_800,
            longitudinalMeters: 1_800
        )
        didCenterOnInitialLocation = true
        mapRegion = region
        addSearchRegion = region
        shouldAutoSearchNearby = true
        isShowingAdd = true
    }

    private func requestInitialLocationIfNeeded() {
        guard didRequestInitialLocation == false else { return }
        didRequestInitialLocation = true

        if let coordinate = locationService.coordinate {
            centerOnInitialLocation(coordinate)
            return
        }

        locationService.requestCurrentLocation()
    }

    private func centerOnInitialLocation(_ coordinate: CLLocationCoordinate2D) {
        guard didCenterOnInitialLocation == false else { return }
        didCenterOnInitialLocation = true
        mapRegion = MKCoordinateRegion(
            center: coordinate,
            latitudinalMeters: 1_800,
            longitudinalMeters: 1_800
        )
    }

    private func searchAroundMapPoint(name: String, coordinate: CLLocationCoordinate2D) {
        mapSearchAnchor = MapSearchAnchor(name: name, coordinate: coordinate)
        mapSearchService.results = []
        mapRegion = MKCoordinateRegion(
            center: coordinate,
            latitudinalMeters: 1_200,
            longitudinalMeters: 1_200
        )

        Task {
            await mapSearchService.searchAroundMapPoint(
                near: coordinate,
                preferredName: (name == "タップ地点" || name == "選択地点") ? nil : name
            )
        }
    }

    private func clearMapSearch() {
        mapSearchAnchor = nil
        mapSearchService.results = []
        mapSearchService.errorMessage = nil
    }
}

private struct MapTapSearchPanel: View {
    let anchor: MapSearchAnchor?
    let results: [RestaurantSearchResult]
    let isLoading: Bool
    let errorMessage: String?
    let onSelect: (RestaurantSearchResult) -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label("検索結果", systemImage: "magnifyingglass")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .frame(width: 28, height: 28)
                        .background(.thinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("周辺検索を閉じる")
            }

            if let anchor {
                Text("\(anchor.name)の周辺")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            if isLoading {
                ProgressView("検索中")
                    .font(.caption)
                    .padding(.vertical, 4)
            } else if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if results.isEmpty {
                Text("候補が見つかりませんでした")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(results) { result in
                            Button {
                                onSelect(result)
                            } label: {
                                MapTapSearchCandidateRow(result: result)
                            }
                            .buttonStyle(.plain)

                            if result.id != results.last?.id {
                                Divider()
                            }
                        }
                    }
                }
                .frame(maxHeight: 320)
            }
        }
        .padding(14)
        .frame(maxWidth: 460, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
    }
}

private struct MapTapSearchCandidateRow: View {
    let result: RestaurantSearchResult

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "fork.knife.circle.fill")
                .font(.title3)
                .foregroundStyle(.green)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 3) {
                Text(result.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(result.address)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if let distanceText = result.distanceText {
                Text(distanceText)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }
}

private struct RestaurantMKMapView: UIViewRepresentable {
    @Binding var region: MKCoordinateRegion
    let restaurants: [Restaurant]
    let searchResults: [RestaurantSearchResult]
    let searchAnchor: MapSearchAnchor?
    let onSelectRestaurant: (Restaurant) -> Void
    let onSelectSearchResult: (RestaurantSearchResult) -> Void
    let onSelectMapPoint: (_ name: String, _ coordinate: CLLocationCoordinate2D) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView(frame: .zero)
        mapView.delegate = context.coordinator
        mapView.showsUserLocation = true
        mapView.showsCompass = true
        mapView.showsScale = true
        mapView.selectableMapFeatures = [.pointsOfInterest]
        mapView.pointOfInterestFilter = Self.foodPointOfInterestFilter
        mapView.setRegion(region, animated: false)

        let tapGesture = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleMapTap(_:))
        )
        tapGesture.numberOfTapsRequired = 1
        tapGesture.cancelsTouchesInView = false
        tapGesture.delegate = context.coordinator
        mapView.addGestureRecognizer(tapGesture)

        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.updateAnnotations(on: mapView)

        if context.coordinator.isClose(mapView.region, to: region) == false {
            mapView.setRegion(region, animated: true)
        }
    }

    private static let foodPointOfInterestFilter = MKPointOfInterestFilter(
        including: [.restaurant, .cafe, .bakery, .winery, .nightlife, .foodMarket]
    )

    final class Coordinator: NSObject, MKMapViewDelegate, UIGestureRecognizerDelegate {
        var parent: RestaurantMKMapView
        private var annotationSignature = ""
        private var pendingMapTapSearch: DispatchWorkItem?
        private var lastMapFeatureSelectionDate = Date.distantPast

        init(parent: RestaurantMKMapView) {
            self.parent = parent
        }

        func updateAnnotations(on mapView: MKMapView) {
            let nextSignature = signature
            guard nextSignature != annotationSignature else { return }

            let removableAnnotations = mapView.annotations.filter {
                $0 is RestaurantMapAnnotation ||
                    $0 is SearchResultMapAnnotation ||
                    $0 is SearchAnchorMapAnnotation
            }
            mapView.removeAnnotations(removableAnnotations)

            let restaurantAnnotations = parent.restaurants.map(RestaurantMapAnnotation.init)
            mapView.addAnnotations(restaurantAnnotations)

            if let searchAnchor = parent.searchAnchor {
                mapView.addAnnotation(SearchAnchorMapAnnotation(anchor: searchAnchor))
            }

            let resultAnnotations = parent.searchResults.map(SearchResultMapAnnotation.init)
            mapView.addAnnotations(resultAnnotations)
            annotationSignature = nextSignature
        }

        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            DispatchQueue.main.async {
                self.parent.region = mapView.region
            }
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is MKUserLocation || annotation is MKMapFeatureAnnotation {
                return nil
            }

            if let annotation = annotation as? RestaurantMapAnnotation {
                let view = markerView(
                    for: annotation,
                    in: mapView,
                    reuseIdentifier: "restaurant-marker"
                )
                view.markerTintColor = markerTintColor(for: annotation.restaurant.status)
                view.glyphImage = UIImage(systemName: annotation.restaurant.status.symbolName)
                view.displayPriority = .required
                return view
            }

            if let annotation = annotation as? SearchResultMapAnnotation {
                let view = markerView(
                    for: annotation,
                    in: mapView,
                    reuseIdentifier: "search-result-marker"
                )
                view.markerTintColor = .systemGreen
                view.glyphImage = UIImage(systemName: "fork.knife")
                view.displayPriority = .defaultHigh
                return view
            }

            if let annotation = annotation as? SearchAnchorMapAnnotation {
                let view = markerView(
                    for: annotation,
                    in: mapView,
                    reuseIdentifier: "search-anchor-marker"
                )
                view.markerTintColor = .systemPink
                view.glyphImage = UIImage(systemName: "scope")
                view.displayPriority = .required
                return view
            }

            return nil
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            guard let annotation = view.annotation else { return }

            if let annotation = annotation as? RestaurantMapAnnotation {
                parent.onSelectRestaurant(annotation.restaurant)
                mapView.deselectAnnotation(annotation, animated: true)
                return
            }

            if let annotation = annotation as? SearchResultMapAnnotation {
                parent.onSelectSearchResult(annotation.result)
                mapView.deselectAnnotation(annotation, animated: true)
                return
            }

            if let annotation = annotation as? SearchAnchorMapAnnotation {
                mapView.deselectAnnotation(annotation, animated: true)
                return
            }

            if let annotation = annotation as? MKMapFeatureAnnotation {
                lastMapFeatureSelectionDate = Date()
                pendingMapTapSearch?.cancel()
                pendingMapTapSearch = nil
                let name = annotation.title?.nilIfBlank ?? "選択地点"
                parent.onSelectMapPoint(name, annotation.coordinate)
                mapView.deselectAnnotation(annotation, animated: true)
            }
        }

        @objc func handleMapTap(_ recognizer: UITapGestureRecognizer) {
            guard recognizer.state == .ended,
                  let mapView = recognizer.view as? MKMapView else {
                return
            }

            let point = recognizer.location(in: mapView)
            guard isTouchingAnnotation(at: point, in: mapView) == false else {
                return
            }

            let coordinate = mapView.convert(point, toCoordinateFrom: mapView)
            let tapDate = Date()
            pendingMapTapSearch?.cancel()
            let workItem = DispatchWorkItem { [weak self] in
                guard let self else {
                    return
                }
                let didSelectMapFeatureForThisTap = self.lastMapFeatureSelectionDate >= tapDate ||
                    Date().timeIntervalSince(self.lastMapFeatureSelectionDate) < 0.35
                guard didSelectMapFeatureForThisTap == false else { return }

                self.parent.onSelectMapPoint("タップ地点", coordinate)
            }
            pendingMapTapSearch = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: workItem)
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var touchedView: UIView? = touch.view
            while let view = touchedView {
                if view is MKAnnotationView || view is UIControl {
                    return false
                }
                touchedView = view.superview
            }
            return true
        }

        func isClose(_ lhs: MKCoordinateRegion, to rhs: MKCoordinateRegion) -> Bool {
            abs(lhs.center.latitude - rhs.center.latitude) < 0.000001 &&
                abs(lhs.center.longitude - rhs.center.longitude) < 0.000001 &&
                abs(lhs.span.latitudeDelta - rhs.span.latitudeDelta) < 0.000001 &&
                abs(lhs.span.longitudeDelta - rhs.span.longitudeDelta) < 0.000001
        }

        private var signature: String {
            let restaurantsSignature = parent.restaurants
                .map { "\($0.id.uuidString):\($0.statusRaw):\($0.latitude):\($0.longitude)" }
                .joined(separator: "|")
            let resultsSignature = parent.searchResults
                .map { "\($0.id.uuidString):\($0.latitude):\($0.longitude)" }
                .joined(separator: "|")
            let anchorSignature = parent.searchAnchor?.signature ?? ""
            return "\(restaurantsSignature)#\(anchorSignature)#\(resultsSignature)"
        }

        private func markerView(
            for annotation: MKAnnotation,
            in mapView: MKMapView,
            reuseIdentifier: String
        ) -> MKMarkerAnnotationView {
            let view = mapView.dequeueReusableAnnotationView(
                withIdentifier: reuseIdentifier
            ) as? MKMarkerAnnotationView ?? MKMarkerAnnotationView(
                annotation: annotation,
                reuseIdentifier: reuseIdentifier
            )
            view.annotation = annotation
            view.canShowCallout = false
            return view
        }

        private func markerTintColor(for status: VisitStatus) -> UIColor {
            switch status {
            case .wantToGo:
                .systemOrange
            case .visited:
                .systemBlue
            case .revisit:
                .systemPink
            case .notMyTaste:
                .systemGray
            case .closed:
                .darkGray
            }
        }

        private func isTouchingAnnotation(at point: CGPoint, in mapView: MKMapView) -> Bool {
            var touchedView = mapView.hitTest(point, with: nil)
            while let view = touchedView {
                if view is MKAnnotationView {
                    return true
                }
                if view == mapView {
                    return false
                }
                touchedView = view.superview
            }
            return false
        }
    }
}

private struct MapSearchAnchor {
    let name: String
    let coordinate: CLLocationCoordinate2D

    var signature: String {
        "\(name):\(coordinate.latitude):\(coordinate.longitude)"
    }
}

private final class RestaurantMapAnnotation: NSObject, MKAnnotation {
    let restaurant: Restaurant

    init(restaurant: Restaurant) {
        self.restaurant = restaurant
    }

    var coordinate: CLLocationCoordinate2D {
        restaurant.coordinate
    }

    var title: String? {
        restaurant.name
    }

    var subtitle: String? {
        restaurant.address
    }
}

private final class SearchResultMapAnnotation: NSObject, MKAnnotation {
    let result: RestaurantSearchResult

    init(result: RestaurantSearchResult) {
        self.result = result
    }

    var coordinate: CLLocationCoordinate2D {
        result.coordinate
    }

    var title: String? {
        result.name
    }

    var subtitle: String? {
        result.address
    }
}

private final class SearchAnchorMapAnnotation: NSObject, MKAnnotation {
    let anchor: MapSearchAnchor

    init(anchor: MapSearchAnchor) {
        self.anchor = anchor
    }

    var coordinate: CLLocationCoordinate2D {
        anchor.coordinate
    }

    var title: String? {
        anchor.name
    }
}
