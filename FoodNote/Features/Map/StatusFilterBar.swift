import SwiftUI

struct StatusFilterBar: View {
    @Binding var selected: Set<VisitStatus>

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(VisitStatus.allCases) { status in
                    Button {
                        toggle(status)
                    } label: {
                        Label(status.displayName, systemImage: status.symbolName)
                            .font(.caption.weight(.semibold))
                            .labelStyle(.titleAndIcon)
                            .lineLimit(1)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(background(for: status), in: Capsule())
                            .foregroundStyle(selected.contains(status) ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
        }
        .background(.ultraThinMaterial)
    }

    private func background(for status: VisitStatus) -> Color {
        selected.contains(status) ? Color(hex: status.colorHex) : Color(.secondarySystemBackground)
    }

    private func toggle(_ status: VisitStatus) {
        if selected.contains(status) {
            selected.remove(status)
        } else {
            selected.insert(status)
        }
    }
}
