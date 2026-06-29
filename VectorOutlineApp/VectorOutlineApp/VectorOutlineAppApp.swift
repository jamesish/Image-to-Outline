import SwiftUI

@main
struct VectorOutlineAppApp: App {
    @StateObject private var router = AppRouter()

    var body: some Scene {
        WindowGroup {
            NavigationStack(path: $router.path) {
                ContentView()
                    .navigationDestination(for: AppRoute.self) { route in
                        switch route {
                        case .adjustment:
                            AdjustmentView()
                        case .result:
                            OutlineResultView()
                        }
                    }
            }
            .environmentObject(router)
        }
    }
}
