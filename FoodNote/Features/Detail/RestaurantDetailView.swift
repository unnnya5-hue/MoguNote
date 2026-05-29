import MapKit
import SwiftData
import SwiftUI

struct RestaurantDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var restaurant: Restaurant
    @State private var isShowingVisitForm = false
    @State private var isShowingShare = false

    private var sortedVisits: [Visit] {
        restaurant.visits.sorted { $0.visitedAt > $1.visitedAt }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Map(initialPosition: .region(MKCoordinateRegion(
                    center: restaurant.coordinate,
                    span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
                ))) {
                    Annotation(restaurant.name, coordinate: restaurant.coordinate) {
                        PinView(status: restaurant.status)
                    }
                }
                .frame(height: 190)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .padding(.horizontal)

                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(restaurant.name)
                            .font(.title.bold())
                            .lineLimit(2)
                        Spacer()
                        RatingStars(rating: restaurant.averageRating)
                    }

                    Text(restaurant.address)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)

                    if let category = restaurant.category {
                        Label(category.name, systemImage: category.sfSymbolName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color(hex: restaurant.status.colorHex))
                    }

                    RestaurantActionsRow(restaurant: restaurant)
                        .padding(.top, 4)
                }
                .padding(.horizontal)

                NativeAdCard()
                    .padding(.horizontal)

                VStack(alignment: .leading, spacing: 12) {
                    Picker("ステータス", selection: Binding(
                        get: { restaurant.status },
                        set: { restaurant.status = $0 }
                    )) {
                        ForEach(VisitStatus.allCases) { status in
                            Text(status.displayName).tag(status)
                        }
                    }
                    .pickerStyle(.segmented)

                    Toggle(isOn: $restaurant.isPinnedToRevisit) {
                        Label("再訪したい", systemImage: "star.fill")
                    }
                    .onChange(of: restaurant.isPinnedToRevisit) { _, newValue in
                        if newValue {
                            restaurant.status = .revisit
                        }
                    }

                    TextField("この店についてのメモ", text: Binding(
                        get: { restaurant.memoNote ?? "" },
                        set: {
                            restaurant.memoNote = $0.nilIfBlank
                            restaurant.updatedAt = Date()
                        }
                    ), axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                }
                .padding(.horizontal)

                HStack {
                    SectionHeader(title: "訪問ノート")
                    Spacer()
                    Button {
                        isShowingVisitForm = true
                    } label: {
                        Label("追加", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.trailing)
                }

                if sortedVisits.isEmpty {
                    EmptyStateView(
                        title: "訪問記録はまだありません",
                        message: "食べたもの、支出、写真、感想を1回ごとに残せます。",
                        systemImage: "note.text"
                    )
                    .padding(.horizontal)
                } else {
                    VStack(spacing: 10) {
                        ForEach(sortedVisits) { visit in
                            NavigationLink {
                                VisitDetailView(visit: visit)
                            } label: {
                                VisitCard(visit: visit)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                }
            }
            .padding(.vertical)
        }
        .navigationTitle("店舗詳細")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isShowingShare = true
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("共有を作る")
            }
        }
        .sheet(isPresented: $isShowingVisitForm) {
            NavigationStack {
                VisitAddView(restaurant: restaurant)
            }
        }
        .sheet(isPresented: $isShowingShare) {
            NavigationStack {
                SharePreviewView(
                    highlightedRestaurant: restaurant,
                    initialTemplate: .magazineCard
                )
            }
        }
        .safeAreaInset(edge: .bottom) {
            AdBanner(adUnitId: AdUnitIds.banner)
        }
    }
}

private struct VisitCard: View {
    let visit: Visit

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(visit.visitedAt, format: .dateTime.year().month().day())
                    .font(.headline)
                Spacer()
                RatingStars(rating: visit.rating.map(Double.init))
            }
            if visit.body.isEmpty == false {
                Text(visit.body)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }
            if let dishesText = visit.dishesText, dishesText.isEmpty == false {
                Label(dishesText, systemImage: "fork.knife")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
