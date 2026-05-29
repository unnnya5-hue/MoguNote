import SwiftData
import SwiftUI

private enum RestaurantListScope: String, CaseIterable, Identifiable {
    case all
    case wantToGo
    case visited
    case revisit
    case notMyTaste
    case closed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "全部"
        case .wantToGo: VisitStatus.wantToGo.displayName
        case .visited: VisitStatus.visited.displayName
        case .revisit: VisitStatus.revisit.displayName
        case .notMyTaste: VisitStatus.notMyTaste.displayName
        case .closed: VisitStatus.closed.displayName
        }
    }

    var status: VisitStatus? {
        switch self {
        case .all: nil
        case .wantToGo: .wantToGo
        case .visited: .visited
        case .revisit: .revisit
        case .notMyTaste: .notMyTaste
        case .closed: .closed
        }
    }
}

private enum RestaurantSort: String, CaseIterable, Identifiable {
    case recent
    case name
    case rating

    var id: String { rawValue }

    var title: String {
        switch self {
        case .recent: "更新順"
        case .name: "五十音"
        case .rating: "評価順"
        }
    }
}

struct RestaurantListView: View {
    @Query(sort: \Restaurant.updatedAt, order: .reverse) private var restaurants: [Restaurant]
    @State private var scope: RestaurantListScope = .all
    @State private var sort: RestaurantSort = .recent
    @State private var isShowingAdd = false
    @State private var isShowingShare = false

    private var visibleRestaurants: [Restaurant] {
        let scoped = restaurants.filter { restaurant in
            guard let status = scope.status else { return true }
            return restaurant.status == status
        }

        switch sort {
        case .recent:
            return scoped.sorted { ($0.latestVisit?.visitedAt ?? $0.updatedAt) > ($1.latestVisit?.visitedAt ?? $1.updatedAt) }
        case .name:
            return scoped.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .rating:
            return scoped.sorted { ($0.averageRating ?? 0) > ($1.averageRating ?? 0) }
        }
    }

    var body: some View {
        List {
            Section {
                Picker("表示", selection: $scope) {
                    ForEach(RestaurantListScope.allCases) { scope in
                        Text(scope.title).tag(scope)
                    }
                }
                .pickerStyle(.segmented)

                Picker("並び順", selection: $sort) {
                    ForEach(RestaurantSort.allCases) { sort in
                        Text(sort.title).tag(sort)
                    }
                }
            }

            if restaurants.isEmpty == false {
                Section {
                    NativeAdCard()
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                }
            }

            if visibleRestaurants.isEmpty {
                EmptyStateView(
                    title: "まだ店舗がありません",
                    message: "マップか追加画面から、自分だけの食の地図を育てていきましょう。",
                    systemImage: "fork.knife.circle"
                )
            } else {
                ForEach(visibleRestaurants) { restaurant in
                    NavigationLink {
                        RestaurantDetailView(restaurant: restaurant)
                    } label: {
                        RestaurantRow(restaurant: restaurant)
                    }
                    .swipeActions(edge: .leading) {
                        Button {
                            restaurant.isPinnedToRevisit.toggle()
                            restaurant.status = restaurant.isPinnedToRevisit ? .revisit : .visited
                        } label: {
                            Label("再訪", systemImage: "star")
                        }
                        .tint(.pink)
                    }
                    .swipeActions(edge: .trailing) {
                        Button {
                            restaurant.status = .closed
                        } label: {
                            Label("閉店", systemImage: "xmark.octagon")
                        }
                        .tint(.gray)
                    }
                }
            }
        }
        .navigationTitle("リスト")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isShowingShare = true
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("共有を作る")
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isShowingAdd = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("店舗を追加")
            }
        }
        .safeAreaInset(edge: .bottom) {
            AdBanner(adUnitId: AdUnitIds.list)
        }
        .sheet(isPresented: $isShowingAdd) {
            NavigationStack {
                AddRestaurantView()
            }
        }
        .sheet(isPresented: $isShowingShare) {
            NavigationStack {
                SharePreviewView()
            }
        }
    }
}
