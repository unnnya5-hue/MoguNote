import SwiftUI
import UIKit

#if canImport(GoogleMobileAds)
import GoogleMobileAds
#endif

@MainActor
enum AdMobBootstrapper {
    private static var didStart = false

    static func startIfNeeded() {
        #if canImport(GoogleMobileAds)
        guard didStart == false else { return }
        didStart = true
        MobileAds.shared.start()
        #endif
    }
}

struct AdBanner: View {
    @EnvironmentObject private var premiumStore: PremiumStore
    let adUnitId: String

    var body: some View {
        if premiumStore.isPremium {
            EmptyView()
        } else {
            #if canImport(GoogleMobileAds)
            GeometryReader { proxy in
                let width = max(proxy.size.width, 320)
                let adSize = currentOrientationAnchoredAdaptiveBanner(width: width)
                BannerViewContainer(adUnitId: adUnitId, adSize: adSize)
                    .frame(width: adSize.size.width, height: adSize.size.height)
                    .frame(maxWidth: .infinity)
                    .background(Color(.systemBackground))
            }
            .frame(height: 64)
            #else
            fallbackBanner
            #endif
        }
    }

    private var fallbackBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "rectangle.and.text.magnifyingglass")
            Text("広告")
                .font(.footnote.weight(.semibold))
        }
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
        .frame(height: 50)
        .background(.thinMaterial)
        .accessibilityLabel("広告")
    }
}

struct NativeAdCard: View {
    @EnvironmentObject private var premiumStore: PremiumStore
    let adUnitId: String

    init(adUnitId: String = AdUnitIds.nativeAdvanced) {
        self.adUnitId = adUnitId
    }

    var body: some View {
        if premiumStore.isPremium {
            EmptyView()
        } else {
            #if canImport(GoogleMobileAds)
            NativeAdContainer(adUnitId: adUnitId)
                .frame(minHeight: 132, maxHeight: 180)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityLabel("広告")
            #else
            fallbackNative
            #endif
        }
    }

    private var fallbackNative: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("広告")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)
            Text("おすすめ情報")
                .font(.headline)
            Text("広告の準備ができるとここに表示されます。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

@MainActor
func activeRootViewController() -> UIViewController? {
    let windowScene = UIApplication.shared.connectedScenes
        .compactMap { $0 as? UIWindowScene }
        .first { $0.activationState == .foregroundActive }
    let rootViewController = windowScene?.windows.first { $0.isKeyWindow }?.rootViewController
    return topViewController(from: rootViewController)
}

@MainActor
private func topViewController(from rootViewController: UIViewController?) -> UIViewController? {
    if let navigationController = rootViewController as? UINavigationController {
        return topViewController(from: navigationController.visibleViewController)
    }

    if let tabBarController = rootViewController as? UITabBarController {
        return topViewController(from: tabBarController.selectedViewController)
    }

    if let presentedViewController = rootViewController?.presentedViewController {
        return topViewController(from: presentedViewController)
    }

    return rootViewController
}

#if canImport(GoogleMobileAds)
private struct BannerViewContainer: UIViewRepresentable {
    let adUnitId: String
    let adSize: AdSize

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: adSize)
        banner.adUnitID = adUnitId
        banner.rootViewController = activeRootViewController()
        banner.load(Request())
        return banner
    }

    func updateUIView(_ banner: BannerView, context: Context) {
        banner.adUnitID = adUnitId
        banner.adSize = adSize
        banner.rootViewController = activeRootViewController()
    }
}

private struct NativeAdContainer: UIViewRepresentable {
    @StateObject private var viewModel: NativeAdViewModel

    init(adUnitId: String) {
        _viewModel = StateObject(wrappedValue: NativeAdViewModel(adUnitId: adUnitId))
    }

    func makeUIView(context: Context) -> NativeAdView {
        makeNativeAdView()
    }

    func updateUIView(_ nativeAdView: NativeAdView, context: Context) {
        guard let nativeAd = viewModel.nativeAd else { return }
        populate(nativeAdView, with: nativeAd)
    }

    private func makeNativeAdView() -> NativeAdView {
        let nativeAdView = NativeAdView()
        nativeAdView.backgroundColor = .secondarySystemBackground
        nativeAdView.layer.cornerRadius = 8
        nativeAdView.clipsToBounds = true

        let attributionLabel = paddedLabel(text: "広告", font: .systemFont(ofSize: 10, weight: .bold))
        attributionLabel.textColor = .secondaryLabel
        attributionLabel.backgroundColor = .tertiarySystemBackground
        attributionLabel.layer.cornerRadius = 3
        attributionLabel.clipsToBounds = true

        let iconView = UIImageView()
        iconView.contentMode = .scaleAspectFill
        iconView.clipsToBounds = true
        iconView.layer.cornerRadius = 8
        iconView.backgroundColor = .tertiarySystemBackground

        let headlineLabel = UILabel()
        headlineLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        headlineLabel.numberOfLines = 2

        let bodyLabel = UILabel()
        bodyLabel.font = .systemFont(ofSize: 12)
        bodyLabel.textColor = .secondaryLabel
        bodyLabel.numberOfLines = 2

        let callToActionButton = UIButton(type: .system)
        callToActionButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        var buttonConfiguration = UIButton.Configuration.filled()
        buttonConfiguration.baseBackgroundColor = .systemGreen
        buttonConfiguration.baseForegroundColor = .white
        buttonConfiguration.contentInsets = NSDirectionalEdgeInsets(top: 7, leading: 10, bottom: 7, trailing: 10)
        callToActionButton.configuration = buttonConfiguration
        callToActionButton.layer.cornerRadius = 7

        let advertiserLabel = UILabel()
        advertiserLabel.font = .systemFont(ofSize: 11)
        advertiserLabel.textColor = .secondaryLabel
        advertiserLabel.numberOfLines = 1

        let mediaView = MediaView()
        mediaView.clipsToBounds = true
        mediaView.layer.cornerRadius = 8
        mediaView.backgroundColor = .tertiarySystemBackground

        let textStack = UIStackView(arrangedSubviews: [headlineLabel, bodyLabel, advertiserLabel])
        textStack.axis = .vertical
        textStack.spacing = 3

        let topStack = UIStackView(arrangedSubviews: [iconView, textStack, callToActionButton])
        topStack.axis = .horizontal
        topStack.alignment = .center
        topStack.spacing = 10

        let contentStack = UIStackView(arrangedSubviews: [attributionLabel, topStack, mediaView])
        contentStack.axis = .vertical
        contentStack.spacing = 8
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        nativeAdView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            contentStack.topAnchor.constraint(equalTo: nativeAdView.topAnchor, constant: 10),
            contentStack.leadingAnchor.constraint(equalTo: nativeAdView.leadingAnchor, constant: 12),
            contentStack.trailingAnchor.constraint(equalTo: nativeAdView.trailingAnchor, constant: -12),
            contentStack.bottomAnchor.constraint(lessThanOrEqualTo: nativeAdView.bottomAnchor, constant: -10),
            attributionLabel.widthAnchor.constraint(equalToConstant: 34),
            iconView.widthAnchor.constraint(equalToConstant: 48),
            iconView.heightAnchor.constraint(equalToConstant: 48),
            callToActionButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 74),
            mediaView.heightAnchor.constraint(equalToConstant: 74)
        ])

        nativeAdView.headlineView = headlineLabel
        nativeAdView.bodyView = bodyLabel
        nativeAdView.callToActionView = callToActionButton
        nativeAdView.iconView = iconView
        nativeAdView.advertiserView = advertiserLabel
        nativeAdView.mediaView = mediaView
        return nativeAdView
    }

    private func populate(_ nativeAdView: NativeAdView, with nativeAd: NativeAd) {
        (nativeAdView.headlineView as? UILabel)?.text = nativeAd.headline
        (nativeAdView.bodyView as? UILabel)?.text = nativeAd.body
        nativeAdView.bodyView?.isHidden = nativeAd.body == nil
        (nativeAdView.iconView as? UIImageView)?.image = nativeAd.icon?.image
        nativeAdView.iconView?.isHidden = nativeAd.icon == nil
        (nativeAdView.advertiserView as? UILabel)?.text = nativeAd.advertiser
        nativeAdView.advertiserView?.isHidden = nativeAd.advertiser == nil
        if let callToActionButton = nativeAdView.callToActionView as? UIButton {
            callToActionButton.configuration?.title = nativeAd.callToAction
        }
        nativeAdView.callToActionView?.isHidden = nativeAd.callToAction == nil
        nativeAdView.callToActionView?.isUserInteractionEnabled = false
        nativeAdView.mediaView?.mediaContent = nativeAd.mediaContent
        nativeAdView.nativeAd = nativeAd
    }

    private func paddedLabel(text: String, font: UIFont) -> UILabel {
        let label = PaddingLabel()
        label.text = text
        label.font = font
        label.textAlignment = .center
        label.insets = UIEdgeInsets(top: 2, left: 4, bottom: 2, right: 4)
        return label
    }
}

@MainActor
private final class NativeAdViewModel: NSObject, ObservableObject, @preconcurrency NativeAdLoaderDelegate {
    @Published var nativeAd: NativeAd?

    private let adUnitId: String
    private var adLoader: AdLoader?

    init(adUnitId: String) {
        self.adUnitId = adUnitId
        super.init()
        refreshAd()
    }

    func refreshAd() {
        adLoader = AdLoader(
            adUnitID: adUnitId,
            rootViewController: activeRootViewController(),
            adTypes: [.native],
            options: nil
        )
        adLoader?.delegate = self
        adLoader?.load(Request())
    }

    func adLoader(_ adLoader: AdLoader, didReceive nativeAd: NativeAd) {
        self.nativeAd = nativeAd
    }

    func adLoader(_ adLoader: AdLoader, didFailToReceiveAdWithError error: Error) {
        nativeAd = nil
    }
}

private final class PaddingLabel: UILabel {
    var insets = UIEdgeInsets.zero

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: insets))
    }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(
            width: size.width + insets.left + insets.right,
            height: size.height + insets.top + insets.bottom
        )
    }
}
#endif
