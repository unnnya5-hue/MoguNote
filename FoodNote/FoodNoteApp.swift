import SwiftData
import SwiftUI

@main
struct FoodNoteApp: App {
    @Environment(\.scenePhase) private var scenePhase
    private let sharedModelContainer = FoodNoteModelContainer.make()
    @StateObject private var premiumStore = PremiumStore()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .modelContainer(sharedModelContainer)
                .environmentObject(premiumStore)
                .task {
                    await AttManager.requestIfNeeded()
                    AdMobBootstrapper.startIfNeeded()
                    await InterstitialAdService.shared.loadAd()
                    await AppOpenAdManager.shared.loadAd()
                    await SeedData.ensureSeedData(in: sharedModelContainer.mainContext)
                    await premiumStore.loadAndObserve()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    guard newPhase == .active else { return }
                    AppOpenAdManager.shared.showAdOnForegroundIfAvailable(
                        isPremium: premiumStore.isPremium
                    )
                }
                .preferredColorScheme(.light)
        }
    }
}
