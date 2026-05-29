import SwiftUI

struct RestaurantRow: View {
    let restaurant: Restaurant

    var body: some View {
        HStack(spacing: 12) {
            thumbnail
                .frame(width: 58, height: 58)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(restaurant.name)
                        .font(.headline)
                        .lineLimit(1)
                    if restaurant.isPinnedToRevisit {
                        Image(systemName: "star.fill")
                            .foregroundStyle(.pink)
                    }
                }

                Text(restaurant.category?.name ?? restaurant.address)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Label(restaurant.status.displayName, systemImage: restaurant.status.symbolName)
                        .font(.caption)
                        .foregroundStyle(Color(hex: restaurant.status.colorHex))
                    RatingStars(rating: restaurant.averageRating)
                }
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var thumbnail: some View {
        if let data = restaurant.latestVisit?.photos.sorted(by: { $0.orderIndex < $1.orderIndex }).first?.imageData,
           let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                Color(hex: restaurant.status.colorHex).opacity(0.18)
                Image(systemName: restaurant.category?.sfSymbolName ?? "fork.knife")
                    .font(.title2)
                    .foregroundStyle(Color(hex: restaurant.status.colorHex))
            }
        }
    }
}
