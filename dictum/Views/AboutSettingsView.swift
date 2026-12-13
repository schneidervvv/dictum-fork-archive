import SwiftUI

struct WaveformLogoView: View {
    var isActive: Bool

    var body: some View {
        Image(nsImage: NSApplication.shared.applicationIconImage)
            .resizable()
            .scaledToFit()
            .scaleEffect(isActive ? 1.02 : 1)
    }
}
