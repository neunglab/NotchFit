import SwiftUI
import AppKit

struct MenuBarDisplayMetrics: Equatable {
    let barHeight: CGFloat
    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let rightAreaWidth: CGFloat?

    static let fallback = Self(barHeight: 24, notchWidth: 0, notchHeight: 0, rightAreaWidth: nil)

    // AppKit exposes the screen's unobscured areas, not frames of other apps' menu items.
    // No capture, Accessibility, status-item creation, polling, or private APIs.
    static func read(screen: NSScreen?) -> Self {
        guard let screen else { return .fallback }
        let systemThickness = NSStatusBar.system.thickness
        let topReserved = max(0, screen.frame.maxY - screen.visibleFrame.maxY)
        let safeTop = screen.safeAreaInsets.top
        let left = screen.auxiliaryTopLeftArea
        let right = screen.auxiliaryTopRightArea
        let measuredNotch: CGFloat
        if let left, let right, safeTop > 0 {
            measuredNotch = max(0, right.minX - left.maxX)
        } else {
            measuredNotch = 0
        }
        let measuredHeight = max(systemThickness, safeTop, topReserved)
        return Self(
            barHeight: min(64, max(18, measuredHeight)),
            notchWidth: measuredNotch,
            notchHeight: measuredNotch > 0 ? safeTop : 0,
            rightAreaWidth: right?.width
        )
    }
}

struct MenuBarPreview: View {
    let settings: Preferences
    let metrics: MenuBarDisplayMetrics

    private var values: MenuBarPreviewValues { .init(settings) }
    private let glyphSize: CGFloat = 15

    var body: some View {
        GeometryReader { geometry in
            // This is a cropped segment of the right-hand menu bar, not a scaled
            // miniature of the whole display. Icon geometry remains constant in points.
            let width = geometry.size.width
            let shownNotch = min(metrics.notchWidth, width * 0.44)
            let remainingWidth = max(0, width - shownNotch)
            let rightWidth = min(remainingWidth, metrics.rightAreaWidth ?? remainingWidth)
            HStack(spacing: 0) {
                if shownNotch > 0 {
                    UnevenRoundedRectangle(bottomLeadingRadius: 7, bottomTrailingRadius: 7)
                        .fill(.black)
                        .frame(width: shownNotch, height: min(metrics.notchHeight, metrics.barHeight))
                        .frame(height: metrics.barHeight, alignment: .top)
                }
                Spacer(minLength: 0)
                HStack(spacing: values.effectiveGap) {
                    Image(systemName: "wifi")
                    Image(systemName: "battery.75percent")
                    Image(systemName: "magnifyingglass")
                        .background {
                            RoundedRectangle(cornerRadius: 5)
                                .fill(.primary.opacity(0.14))
                                .padding(.horizontal, -values.selectionPadding)
                                .frame(height: max(16, metrics.barHeight - 6))
                        }
                    Image(systemName: "slider.horizontal.3")
                }
                .font(.system(size: glyphSize, weight: .medium))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, max(6, values.selectionPadding))
                .frame(width: rightWidth, height: metrics.barHeight, alignment: .trailing)
                .clipped()
            }
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay {
                RoundedRectangle(cornerRadius: 6).strokeBorder(.primary.opacity(0.10), lineWidth: 1)
            }
        }
        .frame(height: metrics.barHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Estimated menu bar preview. Spacing \(settings.spacing.display), selection padding \(settings.padding.display).")
    }
}
