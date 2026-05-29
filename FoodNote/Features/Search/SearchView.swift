import SwiftData
import SwiftUI

struct SearchView: View {
    @Query(sort: \Restaurant.updatedAt, order: .reverse) private var restaurants: [Restaurant]
    @State private var query = ""
    @State private var selectedStatuses: Set<VisitStatus> = []
    @State private var revisitOnly = false

    private var results: [Restaurant] {
        var filter = RestaurantFilter()
        filter.query = query
        filter.statuses = selectedStatuses
        filter.revisitOnly = revisitOnly
        return restaurants.filter { $0.matches(filter) }
    }

    var body: some View {
        List {
            Section {
                TextField("店名、タグ、住所、郵便番号で検索", text: $query)
                    .textInputAutocapitalization(.never)

                Toggle("再訪したいだけ", isOn: $revisitOnly)

                StatusFilterBar(selected: $selectedStatuses)
                    .listRowInsets(EdgeInsets())
            }

            if restaurants.isEmpty == false {
                Section {
                    NativeAdCard()
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                }
            }

            if results.isEmpty {
                EmptyStateView(
                    title: "条件に合う店舗がありません",
                    message: "検索語やステータスを変えて探してみてください。",
                    systemImage: "magnifyingglass"
                )
            } else {
                ForEach(results) { restaurant in
                    NavigationLink {
                        RestaurantDetailView(restaurant: restaurant)
                    } label: {
                        RestaurantRow(restaurant: restaurant)
                    }
                }
            }
        }
        .navigationTitle("検索")
        .safeAreaInset(edge: .bottom) {
            AdBanner(adUnitId: AdUnitIds.search)
        }
    }
}
