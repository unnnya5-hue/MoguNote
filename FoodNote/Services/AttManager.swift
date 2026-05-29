import Foundation

#if canImport(AppTrackingTransparency)
import AppTrackingTransparency
#endif

@MainActor
enum AttManager {
    static func requestIfNeeded() async {
        #if canImport(AppTrackingTransparency)
        guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { return }
        await withCheckedContinuation { continuation in
            ATTrackingManager.requestTrackingAuthorization { _ in
                continuation.resume()
            }
        }
        #endif
    }
}
