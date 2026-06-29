import SwiftUI

enum AppRoute: String, Hashable {
    case adjustment
    case result
}

class AppRouter: ObservableObject {
    @Published var path = NavigationPath()
    @Published var selectedImage: UIImage?
    @Published var contourResult: ContourDetectionResult?
    @Published var contrast: Float = 1.0
    @Published var threshold: Float = 0.5

    func navigate(to route: AppRoute) {
        path.append(route)
    }

    func popToRoot() {
        path = NavigationPath()
        selectedImage = nil
        contourResult = nil
        contrast = 1.0
        threshold = 0.5
    }
}
