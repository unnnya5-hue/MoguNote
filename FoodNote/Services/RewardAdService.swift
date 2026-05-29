import SwiftUI
import UIKit

#if canImport(GoogleMobileAds)
import GoogleMobileAds
#endif

@MainActor
final class RewardAdService: ObservableObject {
    @Published var isLoaded = false

    func load() async {
        isLoaded = false
    }

    func presentRewardForSlots() async -> Int {
        0
    }
}

@MainActor
final class InterstitialAdService: NSObject, ObservableObject {
    static let shared = InterstitialAdService()

    private var naturalBreakCount = 0
    private var lastPresentationDate: Date?

    #if canImport(GoogleMobileAds)
    private var interstitialAd: InterstitialAd?
    private var isLoading = false
    #endif

    func loadAd() async {
        #if canImport(GoogleMobileAds)
        guard isLoading == false, interstitialAd == nil else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            interstitialAd = try await InterstitialAd.load(
                with: AdUnitIds.interstitial,
                request: Request()
            )
            interstitialAd?.fullScreenContentDelegate = self
        } catch {
            interstitialAd = nil
        }
        #endif
    }

    func recordNaturalBreak(isPremium: Bool) {
        guard isPremium == false else { return }
        naturalBreakCount += 1

        Task {
            await loadAd()
            await presentIfReady()
        }
    }

    private func presentIfReady() async {
        #if canImport(GoogleMobileAds)
        guard let interstitialAd,
              let rootViewController = activeRootViewController(),
              shouldPresentFullScreenAd else {
            return
        }

        self.interstitialAd = nil
        lastPresentationDate = Date()
        interstitialAd.present(from: rootViewController)
        #endif
    }

    private var shouldPresentFullScreenAd: Bool {
        if let lastPresentationDate,
           Date().timeIntervalSince(lastPresentationDate) < 180 {
            return false
        }
        return naturalBreakCount == 1 || naturalBreakCount.isMultiple(of: 3)
    }
}

#if canImport(GoogleMobileAds)
extension InterstitialAdService: FullScreenContentDelegate {
    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        Task {
            await loadAd()
        }
    }

    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        Task {
            await loadAd()
        }
    }
}
#endif

@MainActor
final class AppOpenAdManager: NSObject, ObservableObject {
    static let shared = AppOpenAdManager()

    private var foregroundActivationCount = 0
    private var lastPresentationDate: Date?

    #if canImport(GoogleMobileAds)
    private var appOpenAd: AppOpenAd?
    private var isLoading = false
    private var isShowing = false
    private var loadTime: Date?
    private let timeoutInterval: TimeInterval = 4 * 3_600
    #endif

    func loadAd() async {
        #if canImport(GoogleMobileAds)
        guard isLoading == false, isAdAvailable == false else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            appOpenAd = try await AppOpenAd.load(
                with: AdUnitIds.appOpen,
                request: Request()
            )
            appOpenAd?.fullScreenContentDelegate = self
            loadTime = Date()
        } catch {
            appOpenAd = nil
            loadTime = nil
        }
        #endif
    }

    func showAdOnForegroundIfAvailable(isPremium: Bool) {
        guard isPremium == false else { return }
        foregroundActivationCount += 1

        Task {
            await loadAd()
            await presentIfReady()
        }
    }

    private func presentIfReady() async {
        #if canImport(GoogleMobileAds)
        guard foregroundActivationCount > 1,
              isShowing == false,
              isAdAvailable,
              let appOpenAd,
              let rootViewController = activeRootViewController(),
              shouldPresentFullScreenAd else {
            return
        }

        self.appOpenAd = nil
        isShowing = true
        lastPresentationDate = Date()
        appOpenAd.present(from: rootViewController)
        #endif
    }

    private var shouldPresentFullScreenAd: Bool {
        if let lastPresentationDate,
           Date().timeIntervalSince(lastPresentationDate) < 6 * 3_600 {
            return false
        }
        return true
    }

    #if canImport(GoogleMobileAds)
    private var isAdAvailable: Bool {
        guard let loadTime else { return false }
        return Date().timeIntervalSince(loadTime) < timeoutInterval && appOpenAd != nil
    }
    #endif
}

#if canImport(GoogleMobileAds)
extension AppOpenAdManager: FullScreenContentDelegate {
    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        isShowing = false
        Task {
            await loadAd()
        }
    }

    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        isShowing = false
        Task {
            await loadAd()
        }
    }
}
#endif
