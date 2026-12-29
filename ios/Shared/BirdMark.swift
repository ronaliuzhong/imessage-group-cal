import SwiftUI

/// Vector artwork exported from design/brand for both iOS targets.
struct BirdMark: View {
    var body: some View {
        Image("Wordmark")
            .resizable()
            .scaledToFit()
            .accessibilityLabel("Coucal")
    }
}

enum CoucalTheme {
    static let denim = Color(red: 0.27, green: 0.39, blue: 0.50)
    static let paper = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.10, green: 0.10, blue: 0.11, alpha: 1)
            : UIColor(red: 0.99, green: 0.97, blue: 0.94, alpha: 1)
    })
    static let sand = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.19, green: 0.18, blue: 0.17, alpha: 1)
            : UIColor(red: 0.95, green: 0.91, blue: 0.85, alpha: 1)
    })
}
