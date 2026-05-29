import SwiftUI

struct PinView: View {
    let status: VisitStatus

    var body: some View {
        ZStack {
            Circle()
                .fill(.white)
                .frame(width: 34, height: 34)
                .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
            Image(systemName: "mappin.circle.fill")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(Color(hex: status.colorHex))
        }
        .accessibilityLabel(status.displayName)
    }
}
