import SwiftData
import SwiftUI

struct RestaurantFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var navigationState: AppNavigationState
    @EnvironmentObject private var premiumStore: PremiumStore
    @Query(sort: \Category.name) private var categories: [Category]
    @Query private var restaurants: [Restaurant]

    private let prefill: RestaurantSearchResult?

    @State private var name: String
    @State private var address: String
    @State private var latitude: Double
    @State private var longitude: Double
    @State private var phoneNumber: String
    @State private var websiteURL: String
    @State private var priceRangeMin: String = ""
    @State private var priceRangeMax: String = ""
    @State private var openingHoursMemo: String = ""
    @State private var memoNote: String = ""
    @State private var selectedStatus: VisitStatus = .wantToGo
    @State private var selectedCategoryId: UUID?
    @State private var errorMessage: String?

    init(prefill: RestaurantSearchResult?) {
        self.prefill = prefill
        _name = State(initialValue: prefill?.name ?? "")
        _address = State(initialValue: prefill?.address ?? "")
        _latitude = State(initialValue: prefill?.latitude ?? 35.681236)
        _longitude = State(initialValue: prefill?.longitude ?? 139.767125)
        _phoneNumber = State(initialValue: prefill?.phoneNumber ?? "")
        _websiteURL = State(initialValue: prefill?.websiteURL ?? "")
    }

    var body: some View {
        Form {
            if let errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
            }

            Section("基本情報") {
                TextField("店名", text: $name)
                TextField("住所", text: $address, axis: .vertical)
                Picker("カテゴリ", selection: $selectedCategoryId) {
                    Text("未設定").tag(Optional<UUID>.none)
                    ForEach(categories) { category in
                        Label(category.name, systemImage: category.sfSymbolName)
                            .tag(Optional(category.id))
                    }
                }
                Picker("ステータス", selection: $selectedStatus) {
                    ForEach(VisitStatus.allCases) { status in
                        Label(status.displayName, systemImage: status.symbolName)
                            .tag(status)
                    }
                }
            }

            Section("場所") {
                TextField("緯度", value: $latitude, format: .number)
                    .keyboardType(.decimalPad)
                TextField("経度", value: $longitude, format: .number)
                    .keyboardType(.decimalPad)
            }

            Section("任意メモ") {
                TextField("電話番号", text: $phoneNumber)
                    .keyboardType(.phonePad)
                TextField("公式URL", text: $websiteURL)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                HStack {
                    TextField("予算下限", text: $priceRangeMin)
                        .keyboardType(.numberPad)
                    Text("〜")
                    TextField("予算上限", text: $priceRangeMax)
                        .keyboardType(.numberPad)
                }
                TextField("営業時間メモ", text: $openingHoursMemo, axis: .vertical)
                TextField("ひとことメモ", text: $memoNote, axis: .vertical)
            }
        }
        .navigationTitle(prefill == nil ? "手動で追加" : "検索結果から追加")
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
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private func save() {
        let gate = PremiumGate(isPremium: premiumStore.isPremium)
        guard gate.canAddRestaurant(currentCount: restaurants.count) else {
            errorMessage = "無料版では店舗登録は30件までです。プレミアムで無制限になります。"
            return
        }

        let restaurant = Restaurant(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            address: address.trimmingCharacters(in: .whitespacesAndNewlines),
            latitude: latitude,
            longitude: longitude,
            status: selectedStatus
        )
        restaurant.phoneNumber = phoneNumber.nilIfBlank
        restaurant.websiteURL = websiteURL.nilIfBlank
        restaurant.priceRangeMin = Int(priceRangeMin)
        restaurant.priceRangeMax = Int(priceRangeMax)
        restaurant.openingHoursMemo = openingHoursMemo.nilIfBlank
        restaurant.memoNote = memoNote.nilIfBlank
        restaurant.category = selectedCategoryId.flatMap { id in categories.first { $0.id == id } }

        modelContext.insert(restaurant)
        do {
            try modelContext.save()
            let isPremium = premiumStore.isPremium
            navigationState.selectedTab = .list
            dismiss()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                InterstitialAdService.shared.recordNaturalBreak(isPremium: isPremium)
            }
        } catch {
            errorMessage = "保存できませんでした。入力内容を確認してください。"
        }
    }
}
