import SwiftUI
import UIKit

struct RestaurantActionsRow: View {
    let restaurant: Restaurant

    var body: some View {
        HStack(spacing: 10) {
            Button {
                ExternalMapApp.appleMaps.open(coordinate: restaurant.coordinate, name: restaurant.name)
            } label: {
                Label("Apple", systemImage: "map")
            }
            .buttonStyle(.bordered)

            Button {
                ExternalMapApp.googleMaps.open(coordinate: restaurant.coordinate, name: restaurant.name)
            } label: {
                Label("Google", systemImage: "globe.asia.australia")
            }
            .buttonStyle(.bordered)

            if let phoneNumber = restaurant.phoneNumber,
               let url = URL(string: "tel://\(phoneNumber.filter { $0.isNumber })") {
                Button {
                    UIApplication.shared.open(url)
                } label: {
                    Image(systemName: "phone")
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("電話")
            }

            if let websiteURL = restaurant.websiteURL,
               let url = URL(string: websiteURL) {
                Link(destination: url) {
                    Image(systemName: "safari")
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Web")
            }
        }
        .labelStyle(.iconOnly)
    }
}
