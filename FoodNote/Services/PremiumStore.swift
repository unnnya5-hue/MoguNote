import StoreKit

@MainActor
final class PremiumStore: ObservableObject {
    static let productId = "com.unnnya5hue.YORIMICHI.premium"

    @Published private(set) var isPremium = PremiumDebugOverride.isEnabled
    @Published private(set) var product: Product?
    @Published var lastErrorMessage: String?

    func loadAndObserve() async {
        await loadProduct()
        await refresh()

        for await update in Transaction.updates {
            do {
                let transaction = try verified(update)
                await transaction.finish()
                await refresh()
            } catch {
                lastErrorMessage = "購入情報を確認できませんでした。"
            }
        }
    }

    func loadProduct() async {
        guard PremiumDebugOverride.isEnabled == false else { return }

        do {
            let products = try await Product.products(for: [Self.productId])
            product = products.first
        } catch {
            product = nil
            lastErrorMessage = "商品情報を取得できませんでした。"
        }
    }

    func purchase() async throws {
        guard PremiumDebugOverride.isEnabled == false else { return }

        if product == nil {
            await loadProduct()
        }
        guard let product else { return }

        let result = try await product.purchase()
        if case .success(let verification) = result {
            let transaction = try verified(verification)
            await transaction.finish()
            await refresh()
        }
    }

    func restore() async throws {
        guard PremiumDebugOverride.isEnabled == false else { return }

        try await AppStore.sync()
        await refresh()
    }

    func refresh() async {
        guard PremiumDebugOverride.isEnabled == false else {
            isPremium = true
            return
        }

        isPremium = false
        for await result in Transaction.currentEntitlements {
            do {
                let transaction = try verified(result)
                if transaction.productID == Self.productId {
                    isPremium = true
                    return
                }
            } catch {
                lastErrorMessage = "購入状態を確認できませんでした。"
            }
        }
    }

    private func verified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .verified(let signedType):
            return signedType
        case .unverified:
            throw StoreError.failedVerification
        }
    }

    enum StoreError: Error {
        case failedVerification
    }
}

private enum PremiumDebugOverride {
    #if DEBUG
    static let isEnabled = true
    #else
    static let isEnabled = false
    #endif
}
