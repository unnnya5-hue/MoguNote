import CoreLocation
import UIKit

enum ExternalMapApp {
    case appleMaps
    case googleMaps

    func url(for coordinate: CLLocationCoordinate2D, name: String) -> URL? {
        switch self {
        case .appleMaps:
            let query = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            return URL(string: "http://maps.apple.com/?q=\(query)&ll=\(coordinate.latitude),\(coordinate.longitude)")
        case .googleMaps:
            if let appURL = URL(string: "comgooglemaps://?q=\(coordinate.latitude),\(coordinate.longitude)"),
               UIApplication.shared.canOpenURL(appURL) {
                return appURL
            }
            return URL(string: "https://www.google.com/maps/search/?api=1&query=\(coordinate.latitude),\(coordinate.longitude)")
        }
    }

    @MainActor
    func open(coordinate: CLLocationCoordinate2D, name: String) {
        guard let url = url(for: coordinate, name: name) else { return }
        UIApplication.shared.open(url)
    }
}
