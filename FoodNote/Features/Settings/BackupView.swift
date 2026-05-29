import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct BackupView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var premiumStore: PremiumStore
    @State private var exportedURL: URL?
    @State private var isImporting = false
    @State private var message: String?

    var body: some View {
        List {
            if premiumStore.isPremium == false {
                Section {
                    Text("バックアップ機能はプレミアムで利用できます。")
                        .foregroundStyle(.secondary)
                }
            }

            Section("エクスポート") {
                Button {
                    export()
                } label: {
                    Label("JSONを書き出す", systemImage: "square.and.arrow.up")
                }
                .disabled(premiumStore.isPremium == false)

                if let exportedURL {
                    ShareLink(item: exportedURL) {
                        Label("共有する", systemImage: "square.and.arrow.up")
                    }
                }
            }

            Section("インポート") {
                Button {
                    isImporting = true
                } label: {
                    Label("JSONを読み込む", systemImage: "square.and.arrow.down")
                }
                .disabled(premiumStore.isPremium == false)
            }

            if let message {
                Section {
                    Text(message)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("バックアップ")
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                importJSON(from: url)
            case .failure:
                message = "ファイルを選択できませんでした。"
            }
        }
    }

    private func export() {
        do {
            exportedURL = try BackupService(context: modelContext).exportJSON()
            message = "JSONを書き出しました。"
        } catch {
            message = "エクスポートに失敗しました。"
        }
    }

    private func importJSON(from url: URL) {
        do {
            try BackupService(context: modelContext).importJSON(from: url)
            message = "インポートが完了しました。"
        } catch {
            message = "インポートに失敗しました。"
        }
    }
}
