import PhotosUI
import SwiftData
import SwiftUI

struct VisitAddView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var premiumStore: PremiumStore
    @Bindable var restaurant: Restaurant

    @State private var visitedAt = Date()
    @State private var bodyText = ""
    @State private var dishesText = ""
    @State private var spentYenText = ""
    @State private var rating = 4
    @State private var companions = ""
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var selectedPhotoData: [Data] = []
    @State private var errorMessage: String?

    private var maxPhotos: Int {
        PremiumGate(isPremium: premiumStore.isPremium).maxPhotos()
    }

    var body: some View {
        Form {
            if let errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
            }

            Section("訪問") {
                DatePicker("訪問日", selection: $visitedAt, displayedComponents: .date)
                Picker("評価", selection: $rating) {
                    ForEach(1...5, id: \.self) { value in
                        Text(String(repeating: "★", count: value)).tag(value)
                    }
                }
            }

            Section("写真") {
                PhotosPicker(
                    selection: $selectedPhotoItems,
                    maxSelectionCount: maxPhotos,
                    matching: .images
                ) {
                    Label("写真を選ぶ", systemImage: "photo.on.rectangle")
                }

                if selectedPhotoData.isEmpty == false {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(Array(selectedPhotoData.enumerated()), id: \.offset) { _, data in
                                if let image = UIImage(data: data) {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 88, height: 88)
                                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                }
                            }
                        }
                    }
                }

                Text(premiumStore.isPremium ? "最大9枚まで保存できます。" : "無料版では1枚まで保存できます。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("ノート") {
                TextField("今日食べたものや感想を自由に", text: $bodyText, axis: .vertical)
                    .lineLimit(5...10)
                TextField("注文した料理", text: $dishesText)
                TextField("支出（円）", text: $spentYenText)
                    .keyboardType(.numberPad)
                TextField("同行者", text: $companions)
            }
        }
        .navigationTitle("訪問を記録")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("キャンセル") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("保存") {
                    save()
                }
            }
        }
        .onChange(of: selectedPhotoItems) { _, newItems in
            Task {
                await loadPhotos(from: newItems)
            }
        }
    }

    private func loadPhotos(from items: [PhotosPickerItem]) async {
        var loadedData: [Data] = []
        for item in items.prefix(maxPhotos) {
            if let data = try? await item.loadTransferable(type: Data.self) {
                loadedData.append(data)
            }
        }
        selectedPhotoData = loadedData
    }

    private func save() {
        let gate = PremiumGate(isPremium: premiumStore.isPremium)
        guard gate.canAddVisit(currentVisitsForRestaurant: restaurant.visits.count) else {
            errorMessage = "無料版では1店舗あたり5件まで記録できます。"
            return
        }

        let visit = Visit(visitedAt: visitedAt, body: bodyText)
        visit.dishesText = dishesText.nilIfBlank
        visit.spentYen = Int(spentYenText)
        visit.rating = rating
        visit.companions = companions.nilIfBlank
        visit.restaurant = restaurant
        modelContext.insert(visit)

        for (index, data) in selectedPhotoData.prefix(maxPhotos).enumerated() {
            let photo = Photo(imageData: data, orderIndex: index)
            photo.visit = visit
            modelContext.insert(photo)
        }

        if restaurant.status == .wantToGo {
            restaurant.status = .visited
        }
        restaurant.updatedAt = Date()

        do {
            try modelContext.save()
            let isPremium = premiumStore.isPremium
            dismiss()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                InterstitialAdService.shared.recordNaturalBreak(isPremium: isPremium)
            }
        } catch {
            errorMessage = "保存できませんでした。"
        }
    }
}
