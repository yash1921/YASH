import SwiftUI

/// The YASH wordmark (vector, traced from the original artwork). Tinted with foregroundStyle.
struct YashLogo: View {
    var body: some View {
        Image("YashLogo").resizable().renderingMode(.template).scaledToFit()
            .accessibilityLabel("YASH")
    }
}
