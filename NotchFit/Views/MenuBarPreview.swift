import SwiftUI

struct MenuBarPreview: View {
    var spacing: Double
    var padding: Double
    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let distance = CGFloat(5 + spacing * 0.54 + padding * 0.22)
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: 9).fill(.linearGradient(colors: [Color(red: 0.14, green: 0.20, blue: 0.31), Color(red: 0.23, green: 0.35, blue: 0.48)], startPoint: .topLeading, endPoint: .bottomTrailing))
                HStack(spacing: 0) {
                    HStack(spacing: 9) {
                        Image(systemName: "apple.logo").font(.system(size: 13, weight: .semibold))
                        Text("Finder").font(.system(size: 11, weight: .semibold))
                        Text("File").font(.system(size: 11))
                    }
                    Spacer(minLength: 85)
                    HStack(spacing: distance) {
                        Image(systemName: "wifi")
                        Image(systemName: "battery.75percent")
                        Image(systemName: "magnifyingglass")
                            .padding(.horizontal, CGFloat(padding * 0.20))
                            .padding(.vertical, 5)
                            .background(.white.opacity(0.23), in: RoundedRectangle(cornerRadius: 4))
                        Image(systemName: "slider.horizontal.3")
                    }.font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .frame(height: 33)
                UnevenRoundedRectangle(bottomLeadingRadius: 9, bottomTrailingRadius: 9)
                    .fill(.black)
                    .frame(width: min(100, width * 0.23), height: 22)
            }
            .clipped()
        }.frame(height: 42)
         .accessibilityElement(children: .ignore)
         .accessibilityLabel("Simulated menu bar. Spacing \(Int(spacing)), padding \(Int(padding)).")
    }
}
