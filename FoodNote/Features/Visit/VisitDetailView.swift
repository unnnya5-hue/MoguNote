import SwiftUI

struct VisitDetailView: View {
    let visit: Visit

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if visit.photos.isEmpty == false {
                    TabView {
                        ForEach(visit.photos.sorted(by: { $0.orderIndex < $1.orderIndex })) { photo in
                            if let image = UIImage(data: photo.imageData) {
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFill()
                            }
                        }
                    }
                    .frame(height: 280)
                    .tabViewStyle(.page)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text(visit.visitedAt, format: .dateTime.year().month().day())
                        .font(.title2.bold())
                    RatingStars(rating: visit.rating.map(Double.init))

                    if let dishesText = visit.dishesText {
                        Label(dishesText, systemImage: "fork.knife")
                    }
                    if let spentYen = visit.spentYen {
                        Label("\(spentYen)円", systemImage: "yensign.circle")
                    }
                    if let companions = visit.companions {
                        Label(companions, systemImage: "person.2")
                    }

                    Text(visit.body.isEmpty ? "本文なし" : visit.body)
                        .font(.body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding()
        }
        .navigationTitle("訪問ノート")
        .navigationBarTitleDisplayMode(.inline)
    }
}
