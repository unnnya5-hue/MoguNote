struct PremiumGate {
    let isPremium: Bool
    var bonusRestaurantSlots: Int = 0

    private let baseFreeRestaurantLimit = 30

    func canAddRestaurant(currentCount: Int) -> Bool {
        if isPremium { return true }
        return currentCount < baseFreeRestaurantLimit + bonusRestaurantSlots
    }

    func canAddVisit(currentVisitsForRestaurant: Int) -> Bool {
        isPremium || currentVisitsForRestaurant < 5
    }

    func maxPhotos() -> Int {
        isPremium ? 9 : 1
    }

    func shouldShowAds() -> Bool {
        isPremium == false
    }
}
