import MapKit
import SwiftUI

struct AddRestaurantView: View {
    let initialRegion: MKCoordinateRegion?
    let initialQuery: String
    let autoSearchOnAppear: Bool

    init(
        initialRegion: MKCoordinateRegion? = nil,
        initialQuery: String = "",
        autoSearchOnAppear: Bool = false
    ) {
        self.initialRegion = initialRegion
        self.initialQuery = initialQuery
        self.autoSearchOnAppear = autoSearchOnAppear
    }

    var body: some View {
        RestaurantSearchView(
            initialRegion: initialRegion,
            initialQuery: initialQuery,
            autoSearchOnAppear: autoSearchOnAppear
        )
            .navigationTitle("店舗を追加")
            .navigationBarTitleDisplayMode(.inline)
    }
}
