import Foundation
import SwiftData

@Model
final class AppSettings {
    var isPremium: Bool = false
    var themeRaw: String = "system"
    var iCloudSyncEnabled: Bool = false
    var lastReviewPromptedAt: Date?
    var defaultStatusRaw: String = VisitStatus.wantToGo.rawValue

    init() {}
}
