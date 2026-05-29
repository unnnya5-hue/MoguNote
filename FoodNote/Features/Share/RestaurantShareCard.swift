import MapKit
import Photos
import SwiftData
import SwiftUI
import UIKit

@MainActor
func generateShareCard(for restaurant: Restaurant) -> UIImage? {
    let card = RestaurantShareCard(restaurant: restaurant)
        .frame(width: 1080, height: 1080)
    let renderer = ImageRenderer(content: card)
    renderer.scale = 1
    return renderer.uiImage
}

enum ShareTemplate: String, CaseIterable, Identifiable {
    case myMap
    case tierList
    case yearInFood
    case foodType
    case collectionBadge
    case magazineCard
    case receiptCard
    case journalCollage

    var id: String { rawValue }

    var title: String {
        switch self {
        case .myMap: "マイ食マップ"
        case .tierList: "Tier List"
        case .yearInFood: "Year in Food"
        case .foodType: "食タイプ診断"
        case .collectionBadge: "バッジ"
        case .magazineCard: "雑誌風"
        case .receiptCard: "レシート"
        case .journalCollage: "食日記"
        }
    }

    var detail: String {
        switch self {
        case .myMap: "登録店を実際の地図に配置"
        case .tierList: "評価順ランキング"
        case .yearInFood: "今年の食の振り返り"
        case .foodType: "食の傾向を診断"
        case .collectionBadge: "達成状況をカード化"
        case .magazineCard: "1店舗を大きく紹介"
        case .receiptCard: "訪問履歴をレシート風に"
        case .journalCollage: "写真つき日記風"
        }
    }

    var systemImage: String {
        switch self {
        case .myMap: "map.fill"
        case .tierList: "list.star"
        case .yearInFood: "sparkles"
        case .foodType: "person.crop.circle.badge.questionmark"
        case .collectionBadge: "rosette"
        case .magazineCard: "newspaper"
        case .receiptCard: "receipt"
        case .journalCollage: "photo.on.rectangle.angled"
        }
    }

    var isFree: Bool {
        self == .myMap || self == .collectionBadge
    }

    var requiresRestaurant: Bool {
        self == .magazineCard || self == .journalCollage
    }

    var canvasSize: CGSize {
        switch self {
        case .tierList, .yearInFood, .receiptCard:
            CGSize(width: 1080, height: 1920)
        case .magazineCard:
            CGSize(width: 1080, height: 1350)
        case .myMap, .foodType, .collectionBadge, .journalCollage:
            CGSize(width: 1080, height: 1080)
        }
    }

    func isUnlocked(isPremium: Bool) -> Bool {
        isFree || isPremium
    }
}

enum ShareThemeStyle: String, CaseIterable, Identifiable {
    case light
    case dark
    case vintage
    case pastel

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: "Light"
        case .dark: "Dark"
        case .vintage: "Vintage"
        case .pastel: "Pastel"
        }
    }

    var colors: [Color] {
        switch self {
        case .light: [Color(hex: "10B981"), Color(hex: "60A5FA")]
        case .dark: [Color(hex: "111827"), Color(hex: "334155")]
        case .vintage: [Color(hex: "92400E"), Color(hex: "FDE68A")]
        case .pastel: [Color(hex: "F9A8D4"), Color(hex: "A7F3D0")]
        }
    }

    var foreground: Color {
        switch self {
        case .light, .dark, .vintage: .white
        case .pastel: Color(hex: "172554")
        }
    }
}

struct SharePreviewView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var premiumStore: PremiumStore
    @Query(sort: \Restaurant.updatedAt, order: .reverse) private var restaurants: [Restaurant]

    private let highlightedRestaurant: Restaurant?
    @State private var selectedTemplate: ShareTemplate
    @State private var theme: ShareThemeStyle = .light
    @State private var customTitle = ""
    @State private var renderedImage: UIImage?
    @State private var isRendering = false
    @State private var isShowingActivity = false
    @State private var isShowingPremium = false
    @State private var statusMessage: String?
    @State private var activityItems: [Any] = []

    init(
        highlightedRestaurant: Restaurant? = nil,
        initialTemplate: ShareTemplate = .myMap
    ) {
        self.highlightedRestaurant = highlightedRestaurant
        _selectedTemplate = State(initialValue: initialTemplate)
    }

    private var targetRestaurant: Restaurant? {
        highlightedRestaurant ?? restaurants.first
    }

    private var isUnlocked: Bool {
        selectedTemplate.isUnlocked(isPremium: premiumStore.isPremium)
    }

    private var renderKey: String {
        [
            selectedTemplate.rawValue,
            theme.rawValue,
            customTitle,
            targetRestaurant?.id.uuidString ?? "none",
            String(restaurants.count),
            String(restaurants.flatMap(\.visits).count),
            String(premiumStore.isPremium)
        ].joined(separator: "-")
    }

    var body: some View {
        VStack(spacing: 0) {
            templatePicker

            ScrollView {
                VStack(spacing: 18) {
                    previewArea
                    customizationPanel
                }
                .padding(16)
            }

            actionBar
        }
        .navigationTitle("共有を作る")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("閉じる") {
                    dismiss()
                }
            }
        }
        .task(id: renderKey) {
            await rerender()
        }
        .sheet(isPresented: $isShowingActivity) {
            ActivityViewController(activityItems: activityItems)
        }
        .sheet(isPresented: $isShowingPremium) {
            NavigationStack {
                PremiumView()
            }
        }
        .alert("共有", isPresented: Binding(
            get: { statusMessage != nil },
            set: { if $0 == false { statusMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(statusMessage ?? "")
        }
    }

    private var templatePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(ShareTemplate.allCases) { template in
                    Button {
                        selectedTemplate = template
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: template.systemImage)
                                .font(.headline)
                            Text(template.title)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                            if template.isFree == false {
                                Image(systemName: premiumStore.isPremium ? "crown.fill" : "lock.fill")
                                    .font(.caption2)
                                    .foregroundStyle(.orange)
                            }
                        }
                        .frame(width: 92, height: 76)
                        .background(
                            selectedTemplate == template ? Color.accentColor.opacity(0.16) : Color(.secondarySystemBackground),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(selectedTemplate == template ? Color.accentColor : .clear, lineWidth: 1.5)
                        )
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.primary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(Color(.systemBackground))
    }

    private var previewArea: some View {
        VStack(spacing: 12) {
            HStack {
                Label(selectedTemplate.title, systemImage: selectedTemplate.systemImage)
                    .font(.headline)
                Spacer()
                Text(selectedTemplate.isFree ? "無料" : "Premium")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(selectedTemplate.isFree ? Color.green.opacity(0.14) : Color.orange.opacity(0.16), in: Capsule())
            }

            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(.secondarySystemBackground))

                if selectedTemplate.requiresRestaurant, targetRestaurant == nil {
                    unavailableMessage("共有できる店舗がありません")
                } else if isUnlocked == false {
                    lockedPreview
                } else if isRendering {
                    ProgressView("画像を生成中")
                } else if let renderedImage {
                    Image(uiImage: renderedImage)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .shadow(color: .black.opacity(0.12), radius: 12, y: 6)
                        .padding(10)
                } else {
                    unavailableMessage("プレビューを生成できませんでした")
                }
            }
            .frame(maxWidth: .infinity)
            .aspectRatio(selectedTemplate.canvasSize.width / selectedTemplate.canvasSize.height, contentMode: .fit)
            .frame(maxHeight: 520)

            Text(selectedTemplate.detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var lockedPreview: some View {
        VStack(spacing: 12) {
            Image(systemName: "lock.fill")
                .font(.largeTitle)
                .foregroundStyle(.orange)
            Text("このテンプレートはプレミアム限定です")
                .font(.headline)
            Button {
                isShowingPremium = true
            } label: {
                Label("プレミアムで解放", systemImage: "crown.fill")
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }

    private func unavailableMessage(_ text: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "photo.badge.exclamationmark")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text(text)
                .font(.headline)
                .foregroundStyle(.secondary)
        }
        .padding()
    }

    private var customizationPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("カスタマイズ")
                .font(.headline)

            Picker("テーマ", selection: $theme) {
                ForEach(ShareThemeStyle.allCases) { theme in
                    Text(theme.title).tag(theme)
                }
            }
            .pickerStyle(.segmented)

            TextField(defaultTitle, text: $customTitle)
                .textInputAutocapitalization(.never)
                .textFieldStyle(.roundedBorder)

            if selectedTemplate == .yearInFood {
                Text("Year in Food は今年の訪問記録を元に生成します。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var actionBar: some View {
        HStack(spacing: 12) {
            Button {
                saveRenderedImage()
            } label: {
                Label("保存", systemImage: "square.and.arrow.down")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(canUseRenderedImage == false)

            Button {
                shareRenderedImage()
            } label: {
                Label("共有", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(canUseRenderedImage == false)

            Button {
                shareToInstagramStory()
            } label: {
                Image(systemName: "camera.aperture")
                    .frame(width: 44, height: 34)
            }
            .buttonStyle(.bordered)
            .disabled(canUseRenderedImage == false)
            .accessibilityLabel("Instagramストーリー")
        }
        .padding(16)
        .background(.regularMaterial)
    }

    private var canUseRenderedImage: Bool {
        isUnlocked && renderedImage != nil && isRendering == false
    }

    private var defaultTitle: String {
        switch selectedTemplate {
        case .myMap: "私の食の地図"
        case .tierList: "\(Calendar.current.component(.year, from: Date()))年 マイベスト"
        case .yearInFood: "\(Calendar.current.component(.year, from: Date())) Year in Food"
        case .foodType: "食タイプ診断"
        case .collectionBadge: "コレクションバッジ"
        case .magazineCard: targetRestaurant?.name ?? "グルメ雑誌風カード"
        case .receiptCard: "\(Calendar.current.component(.year, from: Date()))年のレシート"
        case .journalCollage: "MY FOOD JOURNAL"
        }
    }

    @MainActor
    private func rerender() async {
        guard isUnlocked,
              selectedTemplate.requiresRestaurant == false || targetRestaurant != nil else {
            renderedImage = nil
            return
        }

        isRendering = true
        defer { isRendering = false }

        renderedImage = await ShareImageRenderer.render(
            template: selectedTemplate,
            restaurants: restaurants,
            highlightedRestaurant: targetRestaurant,
            theme: theme,
            title: customTitle.nilIfBlank ?? defaultTitle
        )
    }

    private func saveRenderedImage() {
        guard let renderedImage else { return }
        Task {
            do {
                try await ShareImageSaver.save(renderedImage)
                statusMessage = "写真ライブラリに保存しました。"
            } catch {
                statusMessage = "保存できませんでした。写真への追加を許可してください。"
            }
        }
    }

    private func shareRenderedImage() {
        guard let renderedImage else { return }
        activityItems = [
            renderedImage,
            "\(selectedTemplate.title) をYORIMICHIで作成しました。 #YORIMICHI"
        ]
        isShowingActivity = true
    }

    private func shareToInstagramStory() {
        guard let renderedImage else { return }
        let didOpen = InstagramStoryShare.openStory(backgroundImage: renderedImage)
        if didOpen == false {
            statusMessage = "Instagramを開けませんでした。通常の共有ボタンから投稿できます。"
        }
    }
}

enum ShareImageRenderer {
    @MainActor
    static func render(
        template: ShareTemplate,
        restaurants: [Restaurant],
        highlightedRestaurant: Restaurant?,
        theme: ShareThemeStyle,
        title: String
    ) async -> UIImage? {
        let stats = ShareStats(restaurants: restaurants)
        let restaurant = highlightedRestaurant ?? restaurants.first
        let mapSnapshot = template == .myMap ? await ShareMapSnapshotRenderer.snapshot(restaurants: restaurants) : nil
        let content = shareCard(
            template: template,
            restaurants: restaurants,
            restaurant: restaurant,
            stats: stats,
            theme: theme,
            title: title,
            mapSnapshot: mapSnapshot
        )
        .frame(width: template.canvasSize.width, height: template.canvasSize.height)

        let renderer = ImageRenderer(content: content)
        renderer.proposedSize = ProposedViewSize(template.canvasSize)
        renderer.scale = 1
        return renderer.uiImage
    }

    @MainActor
    private static func shareCard(
        template: ShareTemplate,
        restaurants: [Restaurant],
        restaurant: Restaurant?,
        stats: ShareStats,
        theme: ShareThemeStyle,
        title: String,
        mapSnapshot: UIImage?
    ) -> AnyView {
        switch template {
        case .myMap:
            AnyView(MyMapShareCard(title: title, restaurants: restaurants, stats: stats, theme: theme, mapSnapshot: mapSnapshot))
        case .tierList:
            AnyView(TierListShareCard(title: title, restaurants: restaurants, theme: theme))
        case .yearInFood:
            AnyView(YearInFoodShareCard(title: title, stats: stats, theme: theme))
        case .foodType:
            AnyView(FoodTypeShareCard(type: FoodTypeCatalog.diagnose(stats: stats), stats: stats))
        case .collectionBadge:
            AnyView(CollectionBadgeShareCard(badge: CollectionBadgeCatalog.bestBadge(stats: stats), stats: stats, theme: theme))
        case .magazineCard:
            AnyView(MagazineShareCard(restaurant: restaurant, theme: theme))
        case .receiptCard:
            AnyView(ReceiptShareCard(title: title, restaurants: restaurants, stats: stats))
        case .journalCollage:
            AnyView(JournalCollageCard(title: title, restaurant: restaurant, visits: stats.recentVisits))
        }
    }
}

struct RestaurantShareCard: View {
    let restaurant: Restaurant

    var body: some View {
        MagazineShareCard(restaurant: restaurant, theme: .light)
            .frame(width: 1080, height: 1080)
            .clipped()
    }
}

private struct MyMapShareCard: View {
    let title: String
    let restaurants: [Restaurant]
    let stats: ShareStats
    let theme: ShareThemeStyle
    let mapSnapshot: UIImage?

    private var visibleRestaurants: [Restaurant] {
        Array(restaurants.prefix(60))
    }

    private var backgroundColors: [Color] {
        switch theme {
        case .light:
            [Color(hex: "F8FAFC"), Color(hex: "BFE7D2"), Color(hex: "2563EB")]
        case .dark:
            [Color(hex: "020617"), Color(hex: "0F766E"), Color(hex: "F59E0B")]
        case .vintage:
            [Color(hex: "FFF7ED"), Color(hex: "E9C46A"), Color(hex: "9A3412")]
        case .pastel:
            [Color(hex: "FFF1F2"), Color(hex: "A7F3D0"), Color(hex: "93C5FD")]
        }
    }

    private var headlineColor: Color {
        switch theme {
        case .dark:
            .white
        default:
            Color(hex: "111827")
        }
    }

    private var accentColor: Color {
        theme == .vintage ? Color(hex: "B45309") : Color(hex: "10B981")
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: backgroundColors, startPoint: .topLeading, endPoint: .bottomTrailing)
            MapPattern()
                .opacity(theme == .dark ? 0.18 : 0.22)

            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("MY FOOD MAP")
                            .font(.system(size: 26, weight: .black, design: .rounded))
                            .tracking(3)
                            .foregroundStyle(accentColor)
                        Text(title)
                            .font(.system(size: 74, weight: .black, design: .rounded))
                            .foregroundStyle(headlineColor)
                            .lineLimit(2)
                            .minimumScaleFactor(0.72)
                        Text("登録したお店の位置を、ひと目で見返せる食べ歩きマップ")
                            .font(.system(size: 27, weight: .semibold))
                            .foregroundStyle(headlineColor.opacity(0.72))
                            .lineLimit(2)
                    }

                    Spacer()

                    ZStack {
                        Circle()
                            .fill(.white.opacity(theme == .dark ? 0.16 : 0.72))
                            .frame(width: 126, height: 126)
                        Image(systemName: "location.north.line.fill")
                            .font(.system(size: 52, weight: .black))
                            .foregroundStyle(accentColor)
                    }
                    .shadow(color: .black.opacity(0.12), radius: 18, y: 10)
                }
                .padding(.top, 58)

                mapPanel

                Spacer()

                HStack(spacing: 22) {
                    ShareStatPill(value: "\(restaurants.count)", label: "登録店")
                    ShareStatPill(value: "\(stats.totalVisits)", label: "訪問")
                    ShareStatPill(value: "\(stats.revisitCount)", label: "再訪候補")
                }
                .frame(maxWidth: .infinity)

                HStack(alignment: .center) {
                    Text("#マイ食マップ")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                    Spacer()
                    YorimichiWatermark(color: headlineColor)
                }
                .foregroundStyle(headlineColor.opacity(0.9))
                .padding(.bottom, 42)
            }
            .padding(.horizontal, 58)
        }
        .frame(width: 1080, height: 1080)
    }

    private var mapPanel: some View {
        ZStack(alignment: .bottomLeading) {
            Group {
                if let mapSnapshot {
                    Image(uiImage: mapSnapshot)
                        .resizable()
                        .scaledToFill()
                } else {
                    fallbackMap
                }
            }
            .frame(width: 964, height: 602)
            .clipped()

            LinearGradient(
                colors: [.clear, .black.opacity(0.58)],
                startPoint: .center,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    Label("\(restaurants.count) SPOTS", systemImage: "mappin.and.ellipse")
                    Label("\(stats.totalVisits) VISITS", systemImage: "fork.knife")
                }
                .font(.system(size: 22, weight: .black, design: .rounded))
                .foregroundStyle(.white.opacity(0.9))

                HStack(spacing: 14) {
                    MapLegendDot(color: Color(hex: VisitStatus.visited.colorHex), label: "行った")
                    MapLegendDot(color: Color(hex: VisitStatus.wantToGo.colorHex), label: "行きたい")
                    MapLegendDot(color: Color(hex: VisitStatus.revisit.colorHex), label: "再訪")
                }
            }
            .padding(28)
        }
        .frame(width: 964, height: 602)
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(.white.opacity(0.72), lineWidth: 8)
        )
        .shadow(color: .black.opacity(0.22), radius: 28, y: 18)
        .padding(.top, 8)
    }

    private var fallbackMap: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: "E0F2FE"), Color(hex: "DCFCE7")], startPoint: .topLeading, endPoint: .bottomTrailing)
            MapPattern()
                .opacity(0.34)
            GeometryReader { proxy in
                ForEach(visibleRestaurants) { restaurant in
                    MapPinDot(status: restaurant.status)
                        .position(position(for: restaurant, in: proxy.size))
                }
            }
            .padding(42)
        }
    }

    private func position(for restaurant: Restaurant, in size: CGSize) -> CGPoint {
        guard let bounds = CoordinateBounds(restaurants: visibleRestaurants) else {
            return CGPoint(x: size.width / 2, y: size.height / 2)
        }
        let x = bounds.xRatio(longitude: restaurant.longitude) * size.width
        let y = (1 - bounds.yRatio(latitude: restaurant.latitude)) * size.height
        return CGPoint(x: x, y: y)
    }
}

private struct TierListShareCard: View {
    let title: String
    let restaurants: [Restaurant]
    let theme: ShareThemeStyle

    private var rankedRestaurants: [Restaurant] {
        restaurants
            .filter { $0.averageRating != nil || $0.visits.isEmpty == false }
            .sorted {
                ($0.averageRating ?? Double($0.visits.count)) > ($1.averageRating ?? Double($1.visits.count))
            }
    }

    private var assignments: [(TierRank, Restaurant)] {
        rankedRestaurants
            .map { (TierRank.rank(for: $0.averageRating ?? Double(min($0.visits.count, 5))), $0) }
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "050816"), Color(hex: "111827"), Color(hex: "3B0764"), Color(hex: "BE123C")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            TierBackgroundPattern()
                .opacity(0.34)

            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("YORIMICHI RANKING")
                            .font(.system(size: 26, weight: .black, design: .rounded))
                            .tracking(3.5)
                            .foregroundStyle(Color(hex: "FDE68A"))
                        Text(title)
                            .font(.system(size: 80, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                            .minimumScaleFactor(0.68)
                        Text("お気に入りの店を、ストーリーに映えるランキングに。")
                            .font(.system(size: 27, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.74))
                    }

                    Spacer()

                    VStack(spacing: 4) {
                        Text("\(rankedRestaurants.count)")
                            .font(.system(size: 52, weight: .black, design: .rounded))
                        Text("PICKS")
                            .font(.system(size: 18, weight: .black, design: .rounded))
                            .tracking(2)
                    }
                    .foregroundStyle(Color(hex: "111827"))
                    .frame(width: 122, height: 122)
                    .background(Color(hex: "FDE68A"), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .rotationEffect(.degrees(3))
                }
                .padding(.top, 78)

                if let topRestaurant = rankedRestaurants.first {
                    SpotlightRestaurantCard(restaurant: topRestaurant)
                } else {
                    EmptyTierListCard()
                }

                VStack(spacing: 16) {
                    ForEach(TierRank.allCases, id: \.self) { tier in
                        TierSectionCard(tier: tier, restaurants: restaurants(for: tier))
                    }
                }

                Spacer()

                HStack {
                    Text("#MYFOODTIER")
                        .font(.system(size: 30, weight: .black, design: .rounded))
                        .tracking(1.8)
                    Spacer()
                    YorimichiWatermark(color: .white)
                }
                .foregroundStyle(.white.opacity(0.9))
                .padding(.bottom, 58)
            }
            .padding(.horizontal, 52)
        }
        .frame(width: 1080, height: 1920)
    }

    private func restaurants(for tier: TierRank) -> [Restaurant] {
        Array(assignments.filter { $0.0 == tier }.map(\.1).prefix(4))
    }
}

private struct YearInFoodShareCard: View {
    let title: String
    let stats: ShareStats
    let theme: ShareThemeStyle

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: "F472B6"), Color(hex: "F59E0B"), Color(hex: "10B981")], startPoint: .topLeading, endPoint: .bottomTrailing)

            VStack(spacing: 38) {
                Spacer()
                Text(String(stats.year))
                    .font(.system(size: 210, weight: .black))
                    .foregroundStyle(.white)
                Text(title)
                    .font(.system(size: 58, weight: .black))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 72)

                HStack(spacing: 34) {
                    BigShareStat(value: "\(stats.yearRestaurants.count)", label: "今年の店")
                    BigShareStat(value: "\(stats.yearVisits.count)", label: "今年の訪問")
                }

                if let top = stats.mostVisitedRestaurant {
                    VStack(spacing: 12) {
                        Text("最も通ったお店")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                        Text(top.name)
                            .font(.system(size: 44, weight: .heavy))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                    }
                    .padding(.horizontal, 70)
                }

                Spacer()
                Text("#YearInFood #YORIMICHI")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.82))
                    .padding(.bottom, 64)
            }
        }
        .frame(width: 1080, height: 1920)
    }
}

private struct FoodTypeShareCard: View {
    let type: FoodTypeResultDisplay
    let stats: ShareStats

    private var revisitRateText: String {
        guard stats.totalRestaurants > 0 else { return "0%" }
        let rate = Double(stats.revisitCount) / Double(stats.totalRestaurants) * 100
        return "\(Int(rate.rounded()))%"
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: type.backgroundColors + [Color(hex: "111827")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            FoodTypeAuraPattern()
                .opacity(0.36)

            VStack(spacing: 24) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("FOOD PERSONALITY")
                            .font(.system(size: 24, weight: .black, design: .rounded))
                            .tracking(3.5)
                            .foregroundStyle(.white.opacity(0.78))
                        Text("食タイプ診断")
                            .font(.system(size: 46, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                    }

                    Spacer()

                    VStack(spacing: 4) {
                        Text("\(stats.totalRestaurants)")
                            .font(.system(size: 44, weight: .black, design: .rounded))
                        Text("SPOTS")
                            .font(.system(size: 16, weight: .black, design: .rounded))
                            .tracking(1.8)
                    }
                    .foregroundStyle(Color(hex: "111827"))
                    .frame(width: 116, height: 104)
                    .background(.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .rotationEffect(.degrees(4))
                }
                .padding(.top, 62)

                Spacer(minLength: 4)

                ZStack {
                    Circle()
                        .stroke(.white.opacity(0.22), lineWidth: 5)
                        .frame(width: 456, height: 456)
                    Circle()
                        .stroke(.white.opacity(0.13), lineWidth: 24)
                        .frame(width: 372, height: 372)
                    Circle()
                        .fill(.white.opacity(0.16))
                        .frame(width: 308, height: 308)
                        .blur(radius: 1)
                    Image(systemName: type.systemImage)
                        .font(.system(size: 158, weight: .black))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.2), radius: 18, y: 10)
                }

                VStack(spacing: 14) {
                    Text(type.displayName)
                        .font(.system(size: 78, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.68)

                    Text(type.description)
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.86))
                        .multilineTextAlignment(.center)
                        .lineLimit(4)
                        .padding(.horizontal, 40)
                }

                HStack(spacing: 14) {
                    FoodTypeMetricTile(value: "\(stats.totalVisits)", label: "訪問", systemImage: "fork.knife")
                    FoodTypeMetricTile(value: stats.topCategoryName ?? "MIX", label: "多いジャンル", systemImage: "square.grid.2x2.fill")
                    FoodTypeMetricTile(value: revisitRateText, label: "再訪率", systemImage: "arrow.triangle.2.circlepath")
                }

                Spacer(minLength: 4)

                HStack {
                    Text("#FOODTYPE")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .tracking(2)
                    Spacer()
                    YorimichiWatermark(color: .white)
                }
                .foregroundStyle(.white.opacity(0.9))
                .padding(.bottom, 46)
            }
            .padding(.horizontal, 56)
        }
        .frame(width: 1080, height: 1080)
    }
}

private struct CollectionBadgeShareCard: View {
    let badge: CollectionBadgeDisplay
    let stats: ShareStats
    let theme: ShareThemeStyle

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "04120D"), Color(hex: "064E3B"), Color(hex: "10B981"), Color(hex: "FDE68A")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            BadgeBurstPattern()
                .opacity(0.36)

            VStack(spacing: 24) {
                HStack {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("COLLECTION BADGE")
                            .font(.system(size: 24, weight: .black, design: .rounded))
                            .tracking(3.4)
                            .foregroundStyle(Color(hex: "FDE68A"))
                        Text("バッジ獲得")
                            .font(.system(size: 52, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    Text("YORIMICHI")
                        .font(.system(size: 20, weight: .black, design: .rounded))
                        .tracking(2.4)
                        .foregroundStyle(Color(hex: "064E3B"))
                        .padding(.horizontal, 20)
                        .padding(.vertical, 14)
                        .background(Color(hex: "FDE68A"), in: Capsule())
                }
                .padding(.top, 64)

                Spacer(minLength: 0)

                ZStack {
                    ForEach(0..<3, id: \.self) { index in
                        Circle()
                            .stroke(.white.opacity(0.12 - Double(index) * 0.025), lineWidth: CGFloat(18 - index * 4))
                            .frame(width: CGFloat(760 - index * 118), height: CGFloat(760 - index * 118))
                    }

                    BadgeSealView(systemImage: badge.systemImage)
                }

                VStack(spacing: 12) {
                    Text(badge.displayName)
                        .font(.system(size: 76, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.68)
                    Text(badge.conditionDescription)
                        .font(.system(size: 29, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.82))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
                .padding(.horizontal, 44)

                HStack(spacing: 14) {
                    BadgeMetricCapsule(value: "\(stats.totalRestaurants)", label: "登録店")
                    BadgeMetricCapsule(value: "\(stats.totalVisits)", label: "訪問")
                    BadgeMetricCapsule(value: "\(stats.frequentRestaurantsCount)", label: "常連")
                }

                Spacer(minLength: 0)

                HStack {
                    Text("#COLLECTIONBADGE")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .tracking(1.8)
                    Spacer()
                    YorimichiWatermark(color: .white)
                }
                .foregroundStyle(.white.opacity(0.9))
                .padding(.bottom, 46)
            }
            .padding(.horizontal, 56)
        }
        .frame(width: 1080, height: 1080)
    }
}

private struct MagazineShareCard: View {
    let restaurant: Restaurant?
    let theme: ShareThemeStyle

    var body: some View {
        ZStack {
            restaurantPhoto
                .frame(width: 1080, height: 1350)
                .clipped()

            LinearGradient(
                colors: [.black.opacity(0.08), .black.opacity(0.22), .black.opacity(0.82)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("YORIMICHI")
                            .font(.system(size: 82, weight: .black, design: .serif))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.24), radius: 12, y: 7)
                        Text("FOOD JOURNAL / RESTAURANT ISSUE")
                            .font(.system(size: 19, weight: .black, design: .rounded))
                            .tracking(3.4)
                            .foregroundStyle(.white.opacity(0.76))
                    }

                    Spacer()

                    Text((restaurant?.category?.name ?? "RESTAURANT").uppercased())
                        .font(.system(size: 20, weight: .black, design: .rounded))
                        .tracking(2.2)
                        .foregroundStyle(Color(hex: "111827"))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 12)
                        .background(Color(hex: "FDE68A"), in: Capsule())
                }
                .padding(.top, 54)

                Spacer()

                HStack(alignment: .bottom, spacing: 18) {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("TODAY'S PICK")
                            .font(.system(size: 24, weight: .black, design: .rounded))
                            .tracking(3)
                            .foregroundStyle(Color(hex: "FDE68A"))

                        Text(restaurant?.name ?? "店舗を選択")
                            .font(.system(size: 86, weight: .black, design: .serif))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                            .minimumScaleFactor(0.62)

                        if let memo = restaurant?.latestVisit?.body.nilIfBlank {
                            Text("\"\(memo)\"")
                                .font(.system(size: 28, weight: .semibold, design: .serif))
                                .italic()
                                .foregroundStyle(.white.opacity(0.86))
                                .lineLimit(3)
                                .padding(.trailing, 28)
                        }
                    }

                    Spacer(minLength: 0)

                    VStack(spacing: 12) {
                        MagazineScoreBadge(rating: restaurant?.averageRating, visits: restaurant?.visits.count ?? 0)
                        Text("#YORIMICHI")
                            .font(.system(size: 20, weight: .black, design: .rounded))
                            .tracking(1.8)
                            .foregroundStyle(.white.opacity(0.8))
                            .rotationEffect(.degrees(90))
                            .frame(width: 34, height: 170)
                    }
                }

                MagazineInfoPanel(restaurant: restaurant)
                    .padding(.top, 34)
                    .padding(.bottom, 48)
            }
            .padding(.horizontal, 54)
        }
        .frame(width: 1080, height: 1350)
        .background(Color(hex: "111827"))
    }

    @ViewBuilder
    private var restaurantPhoto: some View {
        if let image = restaurant?.shareUIImage {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            LinearGradient(colors: theme.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                .overlay {
                    Image(systemName: "fork.knife.circle.fill")
                        .font(.system(size: 190))
                        .foregroundStyle(.white.opacity(0.7))
                }
        }
    }
}

private struct FoodTypeMetricTile: View {
    let value: String
    let label: String
    let systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 26, weight: .black))
                .foregroundStyle(Color(hex: "FDE68A"))
            Text(value)
                .font(.system(size: value.count > 5 ? 27 : 34, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.62)
            Text(label)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.66))
        }
        .padding(18)
        .frame(width: 306, height: 128, alignment: .leading)
        .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(.white.opacity(0.16), lineWidth: 2)
        )
    }
}

private struct FoodTypeAuraPattern: View {
    var body: some View {
        Canvas { context, size in
            for index in 0..<10 {
                let diameter = CGFloat(180 + index * 58)
                let x = index.isMultiple(of: 2) ? size.width * 0.18 : size.width * 0.82
                let y = CGFloat(index) / 9 * size.height
                let rect = CGRect(x: x - diameter / 2, y: y - diameter / 2, width: diameter, height: diameter)
                context.stroke(Path(ellipseIn: rect), with: .color(.white.opacity(0.1)), lineWidth: 4)
            }

            var orbit = Path()
            orbit.addEllipse(in: CGRect(x: size.width * 0.16, y: size.height * 0.25, width: size.width * 0.68, height: size.height * 0.46))
            context.stroke(orbit, with: .color(.white.opacity(0.16)), lineWidth: 5)
        }
    }
}

private struct BadgeSealView: View {
    let systemImage: String

    var body: some View {
        ZStack {
            ForEach(0..<28, id: \.self) { index in
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(hex: "FDE68A"))
                    .frame(width: 34, height: 118)
                    .offset(y: -246)
                    .rotationEffect(.degrees(Double(index) * 360 / 28))
            }

            Circle()
                .fill(Color(hex: "FDE68A"))
                .frame(width: 480, height: 480)
                .shadow(color: .black.opacity(0.24), radius: 28, y: 20)
            Circle()
                .stroke(Color(hex: "064E3B").opacity(0.22), lineWidth: 18)
                .frame(width: 386, height: 386)
            Circle()
                .stroke(.white.opacity(0.6), lineWidth: 4)
                .frame(width: 330, height: 330)

            VStack(spacing: 18) {
                Image(systemName: systemImage)
                    .font(.system(size: 138, weight: .black))
                    .foregroundStyle(Color(hex: "064E3B"))
                Text("UNLOCKED")
                    .font(.system(size: 27, weight: .black, design: .rounded))
                    .tracking(3.2)
                    .foregroundStyle(Color(hex: "064E3B").opacity(0.78))
            }
        }
        .frame(width: 620, height: 620)
    }
}

private struct BadgeMetricCapsule: View {
    let value: String
    let label: String

    var body: some View {
        HStack(spacing: 8) {
            Text(value)
                .font(.system(size: 31, weight: .black, design: .rounded))
            Text(label)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .opacity(0.74)
        }
        .foregroundStyle(Color(hex: "064E3B"))
        .padding(.horizontal, 18)
        .padding(.vertical, 13)
        .background(Color(hex: "FDE68A").opacity(0.96), in: Capsule())
    }
}

private struct BadgeBurstPattern: View {
    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width * 0.5, y: size.height * 0.49)
            for index in 0..<48 {
                let angle = Double(index) * .pi * 2 / 48
                let dx = CGFloat(cos(angle))
                let dy = CGFloat(sin(angle))
                let inner = CGFloat(120 + (index % 2) * 34)
                let outer = CGFloat(650)
                var path = Path()
                path.move(to: CGPoint(x: center.x + dx * inner, y: center.y + dy * inner))
                path.addLine(to: CGPoint(x: center.x + dx * outer, y: center.y + dy * outer))
                context.stroke(path, with: .color(.white.opacity(index.isMultiple(of: 2) ? 0.12 : 0.06)), lineWidth: 3)
            }
        }
    }
}

private struct MagazineScoreBadge: View {
    let rating: Double?
    let visits: Int

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: rating == nil ? "checkmark.seal.fill" : "star.fill")
                .font(.system(size: 32, weight: .black))
            Text(scoreText)
                .font(.system(size: 34, weight: .black, design: .rounded))
            Text(rating == nil ? "VISITS" : "RATING")
                .font(.system(size: 14, weight: .black, design: .rounded))
                .tracking(1.6)
        }
        .foregroundStyle(Color(hex: "111827"))
        .frame(width: 116, height: 116)
        .background(Color(hex: "FDE68A"), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: .black.opacity(0.22), radius: 18, y: 10)
    }

    private var scoreText: String {
        if let rating {
            return String(format: "%.1f", rating)
        }
        return "\(visits)"
    }
}

private struct MagazineInfoPanel: View {
    let restaurant: Restaurant?

    var body: some View {
        HStack(alignment: .center, spacing: 18) {
            MagazineInfoItem(systemImage: "mappin.and.ellipse", title: "AREA", value: restaurant?.address ?? "YORIMICHI")
            Divider()
                .frame(height: 64)
                .overlay(.white.opacity(0.22))
            MagazineInfoItem(systemImage: "calendar", title: "LAST VISIT", value: visitDateText)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
        .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.18), lineWidth: 2)
        )
    }

    private var visitDateText: String {
        guard let date = restaurant?.latestVisit?.visitedAt else { return "FOOD NOTE" }
        return date.formatted(.dateTime.year().month().day())
    }
}

private struct MagazineInfoItem: View {
    let systemImage: String
    let title: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 24, weight: .black))
                .foregroundStyle(Color(hex: "FDE68A"))
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(.white.opacity(0.58))
                Text(value)
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ReceiptShareCard: View {
    let title: String
    let restaurants: [Restaurant]
    let stats: ShareStats

    var body: some View {
        VStack(spacing: 0) {
            ZigZagEdge(color: Color(hex: "FBF7F0"))
            VStack(alignment: .leading, spacing: 20) {
                Text("RESTAURANT RECEIPT")
                    .font(.system(size: 24, weight: .bold, design: .monospaced))
                    .tracking(3)
                Text(title)
                    .font(.system(size: 40, weight: .bold, design: .monospaced))
                    .lineLimit(2)
                Divider().background(.black.opacity(0.5))

                ForEach(Array(restaurants.prefix(18))) { restaurant in
                    HStack(alignment: .firstTextBaseline) {
                        Text(restaurant.name)
                            .font(.system(size: 24, weight: .medium, design: .monospaced))
                            .lineLimit(1)
                        Spacer()
                        Text(restaurant.latestVisit?.visitedAt.formatted(.dateTime.month().day()) ?? "--")
                            .font(.system(size: 18, design: .monospaced))
                    }
                }

                Divider().background(.black.opacity(0.5))
                receiptTotalRow("TOTAL RESTAURANTS", "\(restaurants.count)")
                receiptTotalRow("TOTAL VISITS", "\(stats.totalVisits)")
                if stats.totalSpent > 0 {
                    receiptTotalRow("AMOUNT", "¥\(stats.totalSpent)")
                }
                Spacer()
                Text("#YORIMICHI")
                    .font(.system(size: 18, weight: .bold, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(64)
            .frame(width: 1080, height: 1700, alignment: .top)
            .background(Color(hex: "FBF7F0"))
            ZigZagEdge(color: Color(hex: "FBF7F0"))
        }
        .frame(width: 1080, height: 1920)
        .background(Color(hex: "F1ECE0"))
    }

    private func receiptTotalRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(value)
        }
        .font(.system(size: 26, weight: .bold, design: .monospaced))
    }
}

private struct JournalCollageCard: View {
    let title: String
    let restaurant: Restaurant?
    let visits: [Visit]

    private var photos: [(UIImage, String)] {
        let visitPhotos = visits.flatMap { visit in
            visit.photos.sorted { $0.orderIndex < $1.orderIndex }.compactMap { photo -> (UIImage, String)? in
                guard let image = UIImage(data: photo.imageData) else { return nil }
                return (image, visit.dishesText ?? visit.body.nilIfBlank ?? "Food note")
            }
        }
        if visitPhotos.isEmpty, let image = restaurant?.shareUIImage {
            return [(image, restaurant?.name ?? "Food note")]
        }
        return Array(visitPhotos.prefix(6))
    }

    var body: some View {
        ZStack {
            RuledPaperBackground()
            ForEach(Array(photos.enumerated()), id: \.offset) { index, item in
                PolaroidFrame(image: item.0, caption: item.1)
                    .rotationEffect(.degrees([-7, 5, -3, 7, -5, 4][index % 6]))
                    .position(photoPosition(index))
            }

            Text(title.uppercased())
                .font(.system(size: 42, weight: .heavy, design: .serif))
                .padding(.horizontal, 26)
                .padding(.vertical, 10)
                .background(Color(hex: "FCD34D"))
                .rotationEffect(.degrees(-2))
                .position(x: 540, y: 86)

            VStack {
                Spacer()
                YorimichiWatermark(color: Color(hex: "374151"))
                    .padding(.bottom, 34)
            }
        }
        .frame(width: 1080, height: 1080)
        .background(Color(hex: "FAF7EE"))
    }

    private func photoPosition(_ index: Int) -> CGPoint {
        [
            CGPoint(x: 278, y: 292),
            CGPoint(x: 760, y: 310),
            CGPoint(x: 360, y: 620),
            CGPoint(x: 780, y: 640),
            CGPoint(x: 250, y: 850),
            CGPoint(x: 650, y: 870)
        ][index % 6]
    }
}

private struct ActivityViewController: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

enum InstagramStoryShare {
    static func openStory(backgroundImage: UIImage) -> Bool {
        guard let url = URL(string: "instagram-stories://share"),
              UIApplication.shared.canOpenURL(url),
              let pngData = backgroundImage.pngData() else {
            return false
        }

        UIPasteboard.general.setItems(
            [[
                "com.instagram.sharedSticker.backgroundImage": pngData,
                "com.instagram.sharedSticker.contentURL": "https://example.com/foodnote"
            ]],
            options: [.expirationDate: Date().addingTimeInterval(60 * 5)]
        )
        UIApplication.shared.open(url)
        return true
    }
}

enum ShareImageSaver {
    static func save(_ image: UIImage) async throws {
        let status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        let authorized: Bool

        switch status {
        case .authorized, .limited:
            authorized = true
        case .notDetermined:
            let requested = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            authorized = requested == .authorized || requested == .limited
        case .denied, .restricted:
            authorized = false
        @unknown default:
            authorized = false
        }

        guard authorized else { throw ShareImageSaveError.notAuthorized }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            } completionHandler: { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: ShareImageSaveError.failed)
                }
            }
        }
    }
}

enum ShareImageSaveError: Error {
    case notAuthorized
    case failed
}

private struct ShareStats {
    let restaurants: [Restaurant]
    let visits: [Visit]
    let year: Int
    let yearVisits: [Visit]
    let yearRestaurants: [Restaurant]
    let totalSpent: Int
    let revisitCount: Int
    let frequentRestaurantsCount: Int
    let cafeCount: Int
    let topCategoryName: String?
    let mostVisitedRestaurant: Restaurant?

    init(restaurants: [Restaurant]) {
        let calendar = Calendar.current
        let year = calendar.component(.year, from: Date())
        let visits = restaurants.flatMap(\.visits).sorted { $0.visitedAt > $1.visitedAt }
        let yearVisits = visits.filter { calendar.component(.year, from: $0.visitedAt) == year }
        let yearRestaurantIds = Set(yearVisits.compactMap { $0.restaurant?.id })

        self.restaurants = restaurants
        self.visits = visits
        self.year = year
        self.yearVisits = yearVisits
        self.yearRestaurants = restaurants.filter { yearRestaurantIds.contains($0.id) }
        self.totalSpent = visits.compactMap(\.spentYen).reduce(0, +)
        self.revisitCount = restaurants.filter { $0.status == .revisit || $0.isPinnedToRevisit }.count
        self.frequentRestaurantsCount = restaurants.filter { $0.visits.count >= 3 }.count
        self.cafeCount = restaurants.filter { $0.category?.name == "カフェ" }.count

        self.topCategoryName = Dictionary(grouping: restaurants, by: { $0.category?.name })
            .compactMap { name, list -> (String, Int)? in
                guard let name else { return nil }
                return (name, list.count)
            }
            .max { $0.1 < $1.1 }?.0

        self.mostVisitedRestaurant = restaurants.max { $0.visits.count < $1.visits.count }
    }

    var totalRestaurants: Int { restaurants.count }
    var totalVisits: Int { visits.count }
    var recentVisits: [Visit] { Array(visits.prefix(12)) }
}

private struct FoodTypeResultDisplay {
    let displayName: String
    let description: String
    let systemImage: String
    let backgroundColors: [Color]
}

private enum FoodTypeCatalog {
    static func diagnose(stats: ShareStats) -> FoodTypeResultDisplay {
        let nightVisits = stats.visits.filter {
            let hour = Calendar.current.component(.hour, from: $0.visitedAt)
            return hour >= 22 || hour < 4
        }
        let nightRate = stats.totalVisits == 0 ? 0 : Double(nightVisits.count) / Double(stats.totalVisits)
        let revisitRate = stats.totalRestaurants == 0 ? 0 : Double(stats.frequentRestaurantsCount) / Double(stats.totalRestaurants)
        let averagePrice = averagePrice(restaurants: stats.restaurants)

        if nightRate >= 0.3 && (stats.topCategoryName == "ラーメン" || stats.topCategoryName == "中華") {
            return FoodTypeResultDisplay(displayName: "深夜ラーメンの民", description: "夜更けの一杯にこそ真理がある。あなたの食は、深夜に輝く。", systemImage: "moon.stars.fill", backgroundColors: [Color(hex: "1E293B"), Color(hex: "F59E0B")])
        }
        if stats.cafeCount >= 20 {
            return FoodTypeResultDisplay(displayName: "カフェ巡り職人", description: "豆と空気と時間を読む。カフェの数だけ、心のページが増える。", systemImage: "cup.and.saucer.fill", backgroundColors: [Color(hex: "78350F"), Color(hex: "FDE68A")])
        }
        if stats.totalRestaurants >= 30 && revisitRate < 0.1 {
            return FoodTypeResultDisplay(displayName: "新店ハンター", description: "同じ店に戻らない。あなたは常に、まだ見ぬ味を追っている。", systemImage: "scope", backgroundColors: [Color(hex: "1E40AF"), Color(hex: "60A5FA")])
        }
        if stats.frequentRestaurantsCount >= 5 {
            return FoodTypeResultDisplay(displayName: "常連気質", description: "顔を覚えてもらう関係こそ宝。あなたの胃袋には、行きつけの灯がある。", systemImage: "chair.fill", backgroundColors: [Color(hex: "7C2D12"), Color(hex: "FCA5A5")])
        }
        if (averagePrice ?? 0) >= 10_000 {
            return FoodTypeResultDisplay(displayName: "ハイエンド美食家", description: "値段ではなく、その一皿の物語に投資している。", systemImage: "sparkles", backgroundColors: [Color(hex: "701A75"), Color(hex: "F0ABFC")])
        }
        return FoodTypeResultDisplay(displayName: "食の冒険者", description: "まだ始まったばかり。これから物語が積み重なっていく。", systemImage: "leaf.fill", backgroundColors: [Color(hex: "166534"), Color(hex: "BBF7D0")])
    }

    private static func averagePrice(restaurants: [Restaurant]) -> Int? {
        let prices = restaurants.compactMap { restaurant -> Int? in
            guard let min = restaurant.priceRangeMin,
                  let max = restaurant.priceRangeMax else {
                return nil
            }
            return (min + max) / 2
        }
        guard prices.isEmpty == false else { return nil }
        return prices.reduce(0, +) / prices.count
    }
}

private struct CollectionBadgeDisplay {
    let displayName: String
    let conditionDescription: String
    let systemImage: String
}

private enum CollectionBadgeCatalog {
    static func bestBadge(stats: ShareStats) -> CollectionBadgeDisplay {
        let categoryCounts = Dictionary(grouping: stats.restaurants, by: { $0.category?.name ?? "その他" })
            .mapValues(\.count)

        if categoryCounts["ラーメン", default: 0] >= 10 {
            return CollectionBadgeDisplay(displayName: "ラーメン10店制覇", conditionDescription: "ラーメン店10軒登録", systemImage: "takeoutbag.and.cup.and.straw.fill")
        }
        if categoryCounts["カフェ", default: 0] >= 20 {
            return CollectionBadgeDisplay(displayName: "カフェ巡り20", conditionDescription: "カフェ20軒登録", systemImage: "cup.and.saucer.fill")
        }
        if stats.frequentRestaurantsCount >= 5 {
            return CollectionBadgeDisplay(displayName: "常連の証", conditionDescription: "3回以上訪問した店が5軒", systemImage: "chair.fill")
        }
        if stats.totalRestaurants >= 100 {
            return CollectionBadgeDisplay(displayName: "100店マスター", conditionDescription: "店舗登録100軒突破", systemImage: "100.circle.fill")
        }
        if stats.totalRestaurants >= 10 {
            return CollectionBadgeDisplay(displayName: "食の冒険、はじめの一歩", conditionDescription: "店舗登録10軒突破", systemImage: "fork.knife.circle.fill")
        }
        return CollectionBadgeDisplay(displayName: "YORIMICHI スターター", conditionDescription: "最初の記録を育てはじめました", systemImage: "rosette")
    }
}

private enum TierRank: String, CaseIterable {
    case s = "S"
    case a = "A"
    case b = "B"
    case c = "C"

    var color: Color {
        switch self {
        case .s: Color(hex: "EF4444")
        case .a: Color(hex: "F59E0B")
        case .b: Color(hex: "10B981")
        case .c: Color(hex: "6366F1")
        }
    }

    var caption: String {
        switch self {
        case .s: "ICONIC"
        case .a: "LOVE"
        case .b: "GOOD"
        case .c: "NEXT"
        }
    }

    var description: String {
        switch self {
        case .s: "絶対また行きたい"
        case .a: "かなり好き"
        case .b: "気分で行きたい"
        case .c: "開拓メモ"
        }
    }

    var gradientColors: [Color] {
        switch self {
        case .s: [Color(hex: "FB7185"), Color(hex: "F59E0B")]
        case .a: [Color(hex: "A78BFA"), Color(hex: "38BDF8")]
        case .b: [Color(hex: "34D399"), Color(hex: "22C55E")]
        case .c: [Color(hex: "94A3B8"), Color(hex: "64748B")]
        }
    }

    static func rank(for score: Double) -> TierRank {
        switch score {
        case 4.5...: .s
        case 4.0..<4.5: .a
        case 3.0..<4.0: .b
        default: .c
        }
    }
}

private struct SpotlightRestaurantCard: View {
    let restaurant: Restaurant

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Group {
                if let image = restaurant.shareUIImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        LinearGradient(
                            colors: [Color(hex: "FDE68A"), Color(hex: "FB7185"), Color(hex: "38BDF8")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        Image(systemName: restaurant.category?.sfSymbolName ?? "fork.knife.circle.fill")
                            .font(.system(size: 148, weight: .black))
                            .foregroundStyle(.white.opacity(0.32))
                    }
                }
            }
            .frame(width: 976, height: 272)
            .clipped()

            LinearGradient(colors: [.clear, .black.opacity(0.74)], startPoint: .center, endPoint: .bottom)

            HStack(alignment: .bottom, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("NO.1")
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .tracking(3)
                        .foregroundStyle(Color(hex: "FDE68A"))
                    Text(restaurant.name)
                        .font(.system(size: 48, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .minimumScaleFactor(0.74)
                    HStack(spacing: 12) {
                        Label(restaurant.category?.name ?? "RESTAURANT", systemImage: restaurant.category?.sfSymbolName ?? "fork.knife")
                        if let averageRating = restaurant.averageRating {
                            Label(String(format: "%.1f", averageRating), systemImage: "star.fill")
                        } else {
                            Label("\(restaurant.visits.count) visits", systemImage: "checkmark.circle.fill")
                        }
                    }
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.86))
                }

                Spacer()

                ZStack {
                    Circle()
                        .fill(TierRank.s.color)
                        .frame(width: 96, height: 96)
                    Image(systemName: "crown.fill")
                        .font(.system(size: 42, weight: .black))
                        .foregroundStyle(.white)
                }
            }
            .padding(30)
        }
        .frame(width: 976, height: 272)
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(.white.opacity(0.22), lineWidth: 3)
        )
        .shadow(color: .black.opacity(0.28), radius: 24, y: 18)
    }
}

private struct EmptyTierListCard: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "star.bubble.fill")
                .font(.system(size: 72, weight: .black))
            Text("訪問記録が増えるとランキングができます")
                .font(.system(size: 34, weight: .black, design: .rounded))
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(.white)
        .frame(width: 976, height: 272)
        .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(.white.opacity(0.18), lineWidth: 3)
        )
    }
}

private struct TierSectionCard: View {
    let tier: TierRank
    let restaurants: [Restaurant]

    var body: some View {
        HStack(alignment: .center, spacing: 18) {
            VStack(spacing: 6) {
                Text(tier.rawValue)
                    .font(.system(size: 72, weight: .black, design: .rounded))
                Text(tier.caption)
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .tracking(1.8)
                Text(tier.description)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .opacity(0.78)
                    .lineLimit(1)
            }
            .foregroundStyle(.white)
            .frame(width: 156, height: 178)
            .background(
                LinearGradient(colors: tier.gradientColors, startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 28, style: .continuous)
            )
            .shadow(color: tier.color.opacity(0.32), radius: 16, y: 10)

            VStack(spacing: 8) {
                if restaurants.isEmpty {
                    HStack {
                        Image(systemName: "sparkles")
                            .font(.system(size: 24, weight: .black))
                        Text("まだ候補がありません")
                            .font(.system(size: 25, weight: .bold, design: .rounded))
                        Spacer()
                    }
                    .foregroundStyle(.white.opacity(0.52))
                    .frame(height: 148)
                    .padding(.horizontal, 18)
                } else {
                    ForEach(restaurants.indices, id: \.self) { index in
                        let restaurant = restaurants[index]
                        TierRestaurantChip(index: index, restaurant: restaurant, accent: tier.color)
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(18)
        .frame(width: 976)
        .frame(minHeight: 210)
        .background(.white.opacity(0.115), in: RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(.white.opacity(0.16), lineWidth: 2)
        )
    }
}

private struct TierRestaurantChip: View {
    let index: Int
    let restaurant: Restaurant
    let accent: Color

    var body: some View {
        HStack(spacing: 12) {
            Text(String(index + 1))
                .font(.system(size: 18, weight: .black, design: .rounded))
                .foregroundStyle(Color(hex: "111827"))
                .frame(width: 34, height: 34)
                .background(.white, in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(restaurant.name)
                    .font(.system(size: 25, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)

                Text(restaurant.category?.name ?? restaurant.status.displayName)
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.64))
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if let averageRating = restaurant.averageRating {
                HStack(spacing: 4) {
                    Image(systemName: "star.fill")
                    Text(String(format: "%.1f", averageRating))
                }
                .font(.system(size: 19, weight: .black, design: .rounded))
                .foregroundStyle(Color(hex: "FDE68A"))
            } else {
                Text("\(restaurant.visits.count)")
                    .font(.system(size: 19, weight: .black, design: .rounded))
                    .foregroundStyle(.white.opacity(0.78))
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 42)
        .background(accent.opacity(0.18), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(.white.opacity(0.12), lineWidth: 1)
        )
    }
}

private struct TierBackgroundPattern: View {
    var body: some View {
        Canvas { context, size in
            for index in 0..<14 {
                let diameter = CGFloat(150 + index * 18)
                let x = CGFloat(index % 4) * size.width / 3.4 + CGFloat(index * 11)
                let y = CGFloat(index) * size.height / 13.5
                let rect = CGRect(x: x - diameter / 2, y: y - diameter / 2, width: diameter, height: diameter)
                context.stroke(Path(ellipseIn: rect), with: .color(.white.opacity(0.12)), lineWidth: 3)
            }

            var slashPath = Path()
            for x in stride(from: -size.height, through: size.width, by: 190) {
                slashPath.move(to: CGPoint(x: x, y: size.height))
                slashPath.addLine(to: CGPoint(x: x + size.height * 0.72, y: 0))
            }
            context.stroke(slashPath, with: .color(.white.opacity(0.1)), lineWidth: 4)
        }
    }
}

private struct MapLegendDot: View {
    let color: Color
    let label: String

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(color)
                .frame(width: 15, height: 15)
            Text(label)
                .font(.system(size: 19, weight: .bold, design: .rounded))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.white.opacity(0.18), in: Capsule())
    }
}

private struct MapPattern: View {
    var body: some View {
        Canvas { context, size in
            var path = Path()
            for index in stride(from: -size.height, through: size.width, by: 120) {
                path.move(to: CGPoint(x: index, y: 0))
                path.addQuadCurve(
                    to: CGPoint(x: index + size.height, y: size.height),
                    control: CGPoint(x: index + size.height * 0.5, y: size.height * 0.35)
                )
            }
            context.stroke(path, with: .color(.white), lineWidth: 6)

            var crossPath = Path()
            for y in stride(from: 80, through: size.height, by: 150) {
                crossPath.move(to: CGPoint(x: 0, y: y))
                crossPath.addLine(to: CGPoint(x: size.width, y: y + 70))
            }
            context.stroke(crossPath, with: .color(.white), lineWidth: 3)
        }
    }
}

private struct MapPinDot: View {
    let status: VisitStatus

    var body: some View {
        ZStack {
            Circle()
                .fill(.white)
                .frame(width: 36, height: 36)
            Image(systemName: "mappin.circle.fill")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(Color(hex: status.colorHex))
        }
        .shadow(color: .black.opacity(0.18), radius: 6, y: 4)
    }
}

private struct ShareStatPill: View {
    let value: String
    let label: String

    var body: some View {
        HStack(spacing: 8) {
            Text(value)
                .font(.system(size: 34, weight: .black))
            Text(label)
                .font(.system(size: 22, weight: .semibold))
                .opacity(0.82)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(.white.opacity(0.18), in: Capsule())
    }
}

private struct BigShareStat: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 6) {
            Text(value)
                .font(.system(size: 110, weight: .black))
            Text(label)
                .font(.system(size: 26, weight: .semibold))
                .opacity(0.84)
        }
        .foregroundStyle(.white)
        .frame(width: 320, height: 230)
        .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

private struct YorimichiWatermark: View {
    let color: Color

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: "fork.knife.circle.fill")
            Text("YORIMICHI")
                .font(.system(size: 24, weight: .black))
            Text("#YORIMICHI")
                .font(.system(size: 22, weight: .semibold))
                .opacity(0.75)
        }
        .foregroundStyle(color)
    }
}

private struct ZigZagEdge: View {
    let color: Color

    var body: some View {
        Canvas { context, size in
            let teeth = 34
            let width = size.width / CGFloat(teeth)
            var path = Path()
            path.move(to: CGPoint(x: 0, y: 0))
            for index in 0..<teeth {
                let x1 = CGFloat(index) * width + width / 2
                let x2 = CGFloat(index + 1) * width
                path.addLine(to: CGPoint(x: x1, y: size.height))
                path.addLine(to: CGPoint(x: x2, y: 0))
            }
            path.addLine(to: CGPoint(x: size.width, y: size.height))
            path.addLine(to: CGPoint(x: 0, y: size.height))
            path.closeSubpath()
            context.fill(path, with: .color(color))
        }
        .frame(width: 1080, height: 32)
    }
}

private struct RuledPaperBackground: View {
    var body: some View {
        ZStack {
            Color(hex: "FAF7EE")
            Canvas { context, size in
                var path = Path()
                for y in stride(from: 132, through: size.height, by: 54) {
                    path.move(to: CGPoint(x: 70, y: y))
                    path.addLine(to: CGPoint(x: size.width - 70, y: y))
                }
                context.stroke(path, with: .color(Color(hex: "CBD5E1").opacity(0.45)), lineWidth: 2)

                var margin = Path()
                margin.move(to: CGPoint(x: 128, y: 0))
                margin.addLine(to: CGPoint(x: 128, y: size.height))
                context.stroke(margin, with: .color(Color(hex: "FCA5A5").opacity(0.5)), lineWidth: 3)
            }
        }
    }
}

private struct PolaroidFrame: View {
    let image: UIImage
    let caption: String

    var body: some View {
        VStack(spacing: 12) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 250, height: 230)
                .clipped()
            Text(caption)
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                .lineLimit(1)
                .frame(width: 250)
        }
        .padding(18)
        .padding(.bottom, 18)
        .background(.white)
        .shadow(color: .black.opacity(0.16), radius: 12, y: 8)
    }
}

private struct ShareMapSnapshotPoint {
    let name: String
    let coordinate: CLLocationCoordinate2D
    let colorHex: String
}

private enum ShareMapSnapshotError: Error {
    case failed
}

@MainActor
private enum ShareMapSnapshotRenderer {
    static func snapshot(restaurants: [Restaurant]) async -> UIImage? {
        let points = restaurants
            .filter { CLLocationCoordinate2DIsValid($0.coordinate) }
            .prefix(80)
            .map {
                ShareMapSnapshotPoint(
                    name: $0.name,
                    coordinate: $0.coordinate,
                    colorHex: $0.status.colorHex
                )
            }

        guard points.isEmpty == false else { return nil }

        let options = MKMapSnapshotter.Options()
        options.size = CGSize(width: 964, height: 602)
        options.scale = 2
        options.mapType = .mutedStandard
        options.showsBuildings = true
        options.pointOfInterestFilter = .includingAll
        options.region = region(for: points)
        options.traitCollection = UITraitCollection(userInterfaceStyle: .light)

        do {
            let snapshot = try await makeSnapshot(options: options)
            return draw(points: points, on: snapshot)
        } catch {
            return nil
        }
    }

    private static func makeSnapshot(options: MKMapSnapshotter.Options) async throws -> MKMapSnapshotter.Snapshot {
        try await withCheckedThrowingContinuation { continuation in
            MKMapSnapshotter(options: options).start { snapshot, error in
                if let snapshot {
                    continuation.resume(returning: snapshot)
                } else {
                    continuation.resume(throwing: error ?? ShareMapSnapshotError.failed)
                }
            }
        }
    }

    private static func region(for points: [ShareMapSnapshotPoint]) -> MKCoordinateRegion {
        guard let first = points.first else {
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 35.681236, longitude: 139.767125),
                span: MKCoordinateSpan(latitudeDelta: 0.06, longitudeDelta: 0.06)
            )
        }

        let minLatitude = points.map(\.coordinate.latitude).min() ?? first.coordinate.latitude
        let maxLatitude = points.map(\.coordinate.latitude).max() ?? first.coordinate.latitude
        let minLongitude = points.map(\.coordinate.longitude).min() ?? first.coordinate.longitude
        let maxLongitude = points.map(\.coordinate.longitude).max() ?? first.coordinate.longitude
        let center = CLLocationCoordinate2D(
            latitude: (minLatitude + maxLatitude) / 2,
            longitude: (minLongitude + maxLongitude) / 2
        )

        let latitudeDelta = max((maxLatitude - minLatitude) * 1.45, 0.018)
        let longitudeDelta = max((maxLongitude - minLongitude) * 1.45, 0.018)
        return MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(latitudeDelta: latitudeDelta, longitudeDelta: longitudeDelta)
        )
    }

    private static func draw(points: [ShareMapSnapshotPoint], on snapshot: MKMapSnapshotter.Snapshot) -> UIImage {
        let image = snapshot.image
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = image.scale

        return UIGraphicsImageRenderer(size: image.size, format: format).image { rendererContext in
            image.draw(at: .zero)

            let bounds = CGRect(origin: .zero, size: image.size).insetBy(dx: -44, dy: -44)
            let plottedPoints = points.prefix(44).compactMap { point -> (ShareMapSnapshotPoint, CGPoint)? in
                let screenPoint = snapshot.point(for: point.coordinate)
                guard bounds.contains(screenPoint) else { return nil }
                return (point, screenPoint)
            }

            drawRoute(points: plottedPoints.map { $0.1 }, in: rendererContext.cgContext)

            for (index, plottedPoint) in plottedPoints.enumerated() {
                drawMarker(
                    at: plottedPoint.1,
                    color: UIColor.shareColor(hex: plottedPoint.0.colorHex),
                    number: index < 12 ? "\(index + 1)" : nil,
                    in: rendererContext.cgContext
                )
            }
        }
    }

    private static func drawRoute(points: [CGPoint], in context: CGContext) {
        guard points.count >= 2 else { return }

        context.saveGState()
        context.setLineWidth(6)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.setLineDash(phase: 0, lengths: [16, 12])
        context.setStrokeColor(UIColor.white.withAlphaComponent(0.88).cgColor)
        context.setShadow(offset: CGSize(width: 0, height: 2), blur: 5, color: UIColor.black.withAlphaComponent(0.18).cgColor)

        let path = UIBezierPath()
        path.move(to: points[0])
        for point in points.dropFirst().prefix(13) {
            path.addLine(to: point)
        }
        context.addPath(path.cgPath)
        context.strokePath()
        context.restoreGState()
    }

    private static func drawMarker(at point: CGPoint, color: UIColor, number: String?, in context: CGContext) {
        let outerRadius: CGFloat = number == nil ? 16 : 20
        let innerRadius: CGFloat = number == nil ? 11 : 15

        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: 5), blur: 9, color: UIColor.black.withAlphaComponent(0.28).cgColor)
        UIColor.white.setFill()
        UIBezierPath(ovalIn: CGRect(x: point.x - outerRadius, y: point.y - outerRadius, width: outerRadius * 2, height: outerRadius * 2)).fill()
        context.restoreGState()

        color.setFill()
        UIBezierPath(ovalIn: CGRect(x: point.x - innerRadius, y: point.y - innerRadius, width: innerRadius * 2, height: innerRadius * 2)).fill()

        if let number {
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 13, weight: .black),
                .foregroundColor: UIColor.white
            ]
            let size = number.size(withAttributes: attributes)
            number.draw(
                at: CGPoint(x: point.x - size.width / 2, y: point.y - size.height / 2),
                withAttributes: attributes
            )
        }
    }
}

private struct CoordinateBounds {
    let minLatitude: Double
    let maxLatitude: Double
    let minLongitude: Double
    let maxLongitude: Double

    init?(restaurants: [Restaurant]) {
        guard let first = restaurants.first else { return nil }
        var minLatitude = first.latitude
        var maxLatitude = first.latitude
        var minLongitude = first.longitude
        var maxLongitude = first.longitude

        for restaurant in restaurants.dropFirst() {
            minLatitude = min(minLatitude, restaurant.latitude)
            maxLatitude = max(maxLatitude, restaurant.latitude)
            minLongitude = min(minLongitude, restaurant.longitude)
            maxLongitude = max(maxLongitude, restaurant.longitude)
        }

        if abs(maxLatitude - minLatitude) < 0.001 {
            minLatitude -= 0.01
            maxLatitude += 0.01
        }
        if abs(maxLongitude - minLongitude) < 0.001 {
            minLongitude -= 0.01
            maxLongitude += 0.01
        }

        self.minLatitude = minLatitude
        self.maxLatitude = maxLatitude
        self.minLongitude = minLongitude
        self.maxLongitude = maxLongitude
    }

    func xRatio(longitude: Double) -> CGFloat {
        CGFloat((longitude - minLongitude) / (maxLongitude - minLongitude))
            .clamped(to: 0.06...0.94)
    }

    func yRatio(latitude: Double) -> CGFloat {
        CGFloat((latitude - minLatitude) / (maxLatitude - minLatitude))
            .clamped(to: 0.06...0.94)
    }
}

private extension CGFloat {
    func clamped(to range: ClosedRange<CGFloat>) -> CGFloat {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}

private extension UIColor {
    static func shareColor(hex: String) -> UIColor {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)

        let red = CGFloat((value >> 16) & 0xFF) / 255
        let green = CGFloat((value >> 8) & 0xFF) / 255
        let blue = CGFloat(value & 0xFF) / 255
        return UIColor(red: red, green: green, blue: blue, alpha: 1)
    }
}

private extension Restaurant {
    var shareUIImage: UIImage? {
        latestVisit?.photos
            .sorted { $0.orderIndex < $1.orderIndex }
            .compactMap { UIImage(data: $0.imageData) }
            .first
    }
}
