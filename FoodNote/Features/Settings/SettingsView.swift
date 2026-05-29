import SwiftData
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var premiumStore: PremiumStore

    var body: some View {
        List {
            Section("プレミアム") {
                NavigationLink {
                    PremiumView()
                } label: {
                    Label(premiumStore.isPremium ? "プレミアム有効" : "プレミアム購入", systemImage: "crown")
                }
            }

            Section("管理") {
                NavigationLink {
                    TagManagerView()
                } label: {
                    Label("タグ・カテゴリ", systemImage: "tag")
                }

                NavigationLink {
                    BackupView()
                } label: {
                    Label("エクスポート / インポート", systemImage: "square.and.arrow.up.on.square")
                }
            }

            Section("アプリ") {
                Link(destination: URL(string: "https://example.com/foodnote/support.html")!) {
                    Label("サポート", systemImage: "questionmark.circle")
                }
                Link(destination: URL(string: "https://example.com/foodnote/privacy.html")!) {
                    Label("プライバシーポリシー", systemImage: "lock")
                }
            }
        }
        .navigationTitle("設定")
        .safeAreaInset(edge: .bottom) {
            AdBanner(adUnitId: AdUnitIds.settings)
        }
    }
}
