import SwiftUI
import UIKit

/// Municipal transit wayfinding palette & layout tokens.
/// Adaptive across Light and Dark appearances with high outdoor legibility.
enum TransitTheme {
    // MARK: - Surfaces & Canvas

    static let canvas = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.063, green: 0.075, blue: 0.071, alpha: 1) // #101312
            : UIColor(red: 0.957, green: 0.965, blue: 0.957, alpha: 1) // #F4F6F4
    })

    static let surface = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.102, green: 0.118, blue: 0.110, alpha: 1) // #1A1E1C
            : UIColor.white                                           // #FFFFFF
    })

    static let surfaceMuted = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.145, green: 0.165, blue: 0.155, alpha: 1) // #252A27
            : UIColor(red: 0.925, green: 0.937, blue: 0.929, alpha: 1) // #ECEFED
    })

    static let hairline = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.180, green: 0.204, blue: 0.192, alpha: 1) // #2E3431
            : UIColor(red: 0.886, green: 0.906, blue: 0.894, alpha: 1) // #E2E7E4
    })

    // MARK: - Ink

    static let inkPrimary = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.945, green: 0.957, blue: 0.949, alpha: 1) // #F1F4F2
            : UIColor(red: 0.078, green: 0.098, blue: 0.090, alpha: 1) // #141917
    })

    static let inkSecondary = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.588, green: 0.631, blue: 0.612, alpha: 1) // #96A19C
            : UIColor(red: 0.357, green: 0.400, blue: 0.380, alpha: 1) // #5B6661
    })

    static let inkTertiary = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.400, green: 0.439, blue: 0.420, alpha: 1) // #66706B
            : UIColor(red: 0.549, green: 0.592, blue: 0.573, alpha: 1) // #8C9792
    })

    // MARK: - Signature Transit Accents

    /// Primary route spine, active headsign, and live bus signal.
    static let routePine = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.153, green: 0.690, blue: 0.518, alpha: 1) // #27B084
            : UIColor(red: 0.043, green: 0.431, blue: 0.310, alpha: 1) // #0B6E4F
    })

    static let routePineSoft = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.153, green: 0.690, blue: 0.518, alpha: 0.18)
            : UIColor(red: 0.043, green: 0.431, blue: 0.310, alpha: 0.10)
    })

    /// Reserved strictly for watched stations.
    static let watchedCrimson = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.941, green: 0.392, blue: 0.322, alpha: 1) // #F06452
            : UIColor(red: 0.784, green: 0.243, blue: 0.169, alpha: 1) // #C83E2B
    })

    static let watchedCrimsonSoft = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.941, green: 0.392, blue: 0.322, alpha: 0.12)
            : UIColor(red: 0.784, green: 0.243, blue: 0.169, alpha: 0.065)
    })

    /// Approaching bus ETA countdown signal.
    static let signalAmber = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.961, green: 0.651, blue: 0.137, alpha: 1) // #F5A623
            : UIColor(red: 0.761, green: 0.404, blue: 0.000, alpha: 1) // #C26700
    })

    static let signalAmberSoft = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.961, green: 0.651, blue: 0.137, alpha: 0.18)
            : UIColor(red: 0.761, green: 0.404, blue: 0.000, alpha: 0.11)
    })

    // MARK: - Geometry

    static let spineWidth: CGFloat = 4
    static let gutterWidth: CGFloat = 34
}
