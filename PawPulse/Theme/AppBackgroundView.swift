import SwiftUI
import UIKit

struct AppBackgroundView: View {
    @Environment(BackgroundSettings.self) private var backgroundSettings
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            if backgroundSettings.isEnabled,
               backgroundSettings.source != .none,
               let image = backgroundSettings.currentImage {
                GeometryReader { proxy in
                    // Overscale past the viewport so Gaussian blur never feathers screen edges.
                    let bleed = max(24, CGFloat(backgroundSettings.blurRadius) * 2.2)
                    ZStack {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(
                                width: proxy.size.width + bleed * 2,
                                height: proxy.size.height + bleed * 2
                            )
                            .position(
                                x: proxy.size.width / 2,
                                y: proxy.size.height / 2
                            )
                            .blur(radius: CGFloat(backgroundSettings.blurRadius), opaque: true)

                        dimOverlay
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
                }
            } else {
                Color(uiColor: .systemGroupedBackground)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var dimOverlay: Color {
        if colorScheme == .dark {
            return Color.black.opacity(backgroundSettings.dimAmount)
        }
        return Color.white.opacity(backgroundSettings.dimAmount * 0.9)
    }
}

extension View {
    func pawPulseScreenBackground() -> some View {
        scrollContentBackground(.hidden)
            .background {
                AppBackgroundView()
                    .ignoresSafeArea()
            }
    }

    func pawPulseFrostedListRow() -> some View {
        listRowBackground(Rectangle().fill(PawPulseTheme.cardMaterial))
    }
}
