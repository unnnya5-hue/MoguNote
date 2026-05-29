import SwiftUI
import UIKit

enum FoodNoteTab: Hashable {
    case map
    case list
    case search
    case settings
}

@MainActor
final class AppNavigationState: ObservableObject {
    @Published var selectedTab: FoodNoteTab = .map
}

struct RootTabView: View {
    @StateObject private var navigationState = AppNavigationState()

    var body: some View {
        TabView(selection: $navigationState.selectedTab) {
            NavigationStack {
                MapHomeView()
            }
            .tabItem {
                Label("マップ", systemImage: "map")
            }
            .tag(FoodNoteTab.map)

            NavigationStack {
                RestaurantListView()
            }
            .tabItem {
                Label("リスト", systemImage: "list.bullet")
            }
            .tag(FoodNoteTab.list)

            NavigationStack {
                SearchView()
            }
            .tabItem {
                Label("検索", systemImage: "magnifyingglass")
            }
            .tag(FoodNoteTab.search)

            NavigationStack {
                SettingsView()
            }
            .tabItem {
                Label("設定", systemImage: "gearshape")
            }
            .tag(FoodNoteTab.settings)
        }
        .background(KeyboardDismissTapInstaller())
        .environmentObject(navigationState)
    }
}

private struct KeyboardDismissTapInstaller: UIViewRepresentable {
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> KeyboardDismissHostingView {
        let view = KeyboardDismissHostingView()
        view.isUserInteractionEnabled = false
        view.onMoveToWindow = { window in
            context.coordinator.install(on: window)
        }
        return view
    }

    func updateUIView(_ uiView: KeyboardDismissHostingView, context: Context) {
        context.coordinator.install(on: uiView.window)
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        private weak var installedWindow: UIWindow?
        private weak var recognizer: UITapGestureRecognizer?

        func install(on window: UIWindow?) {
            guard let window, installedWindow !== window else { return }

            if let recognizer, let installedWindow {
                installedWindow.removeGestureRecognizer(recognizer)
            }

            let recognizer = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
            recognizer.cancelsTouchesInView = false
            recognizer.delegate = self
            window.addGestureRecognizer(recognizer)

            self.installedWindow = window
            self.recognizer = recognizer
        }

        @objc private func dismissKeyboard() {
            UIApplication.shared.sendAction(
                #selector(UIResponder.resignFirstResponder),
                to: nil,
                from: nil,
                for: nil
            )
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard let view = touch.view else { return true }
            return view.shouldDismissKeyboardFromTap
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }
    }
}

private final class KeyboardDismissHostingView: UIView {
    var onMoveToWindow: ((UIWindow?) -> Void)?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        onMoveToWindow?(window)
    }
}

private extension UIView {
    var shouldDismissKeyboardFromTap: Bool {
        var view: UIView? = self
        while let currentView = view {
            if currentView is UITextField
                || currentView is UITextView
                || currentView is UISearchBar {
                return false
            }

            if currentView is UIControl {
                return false
            }

            view = currentView.superview
        }

        return true
    }
}
