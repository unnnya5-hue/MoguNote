import SwiftUI

struct PremiumView: View {
    @EnvironmentObject private var premiumStore: PremiumStore

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Label("プレミアム", systemImage: "crown.fill")
                        .font(.title2.bold())
                        .foregroundStyle(.orange)
                    Text("広告非表示、店舗と訪問ノートの無制限化、バックアップ機能、写真9枚添付、共有テンプレート全解放を有効にします。")
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 8)
            }

            Section("機能") {
                Label("登録店舗数が無制限", systemImage: "infinity")
                Label("訪問ノートが無制限", systemImage: "note.text")
                Label("写真を最大9枚まで保存", systemImage: "photo.stack")
                Label("JSONバックアップ", systemImage: "externaldrive")
                Label("共有テンプレート8種類を全解放", systemImage: "square.and.arrow.up")
            }

            Section {
                Button {
                    Task {
                        try? await premiumStore.purchase()
                    }
                } label: {
                    Text(premiumStore.product?.displayPrice ?? "購入")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button("購入を復元") {
                    Task {
                        try? await premiumStore.restore()
                    }
                }
                .frame(maxWidth: .infinity)
            }

            if let lastErrorMessage = premiumStore.lastErrorMessage {
                Section {
                    Text(lastErrorMessage)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("プレミアム")
        .task {
            await premiumStore.loadProduct()
            await premiumStore.refresh()
        }
    }
}
