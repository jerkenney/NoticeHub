import SwiftUI
import AppKit
import AlertCore

private extension NoticeCategory {
    // Pixel boundaries differ between the two sheets. Exclude the separator lines.
    func signalRows(dark: Bool) -> Range<Int>? {
        switch self {
        case .general: return 2..<198
        case .update: return 203..<397
        case .maintenance: return 403..<598
        case .security: return 603..<799
        case .success: return dark ? 804..<978 : 804..<999
        case .systemDown: return dark ? 983..<1171 : 1004..<1199
        case .systemUp: return dark ? 1177..<1368 : 1204..<1400
        case .restart: return nil
        }
    }
}

@MainActor
struct NoticeBanner: View {
    let entry: NoticeEntry
    let sender: String?
    let short: Bool
    let opaque: Bool
    let surface: Color
    @Environment(\.colorScheme) private var scheme

    private static let light = loadArtwork(dark: false)
    private static let dark = loadArtwork(dark: true)

    private static func loadArtwork(dark: Bool) -> [NoticeCategory: NSImage] {
        var images: [NoticeCategory: NSImage] = [:]
        images[.restart] = NSImage(named: dark ? "RestartDark" : "RestartLight")
        guard let sheet = NSImage(named: dark ? "SignalDark" : "SignalLight")?
                .cgImage(forProposedRect: nil, context: nil, hints: nil),
              sheet.width == 1122, sheet.height == 1402 else { return images }
        for category in NoticeCategory.allCases {
            guard let rows = category.signalRows(dark: dark) else { continue }
            let rect = CGRect(x: 0, y: rows.lowerBound, width: sheet.width, height: rows.count)
            if let crop = sheet.cropping(to: rect) {
                images[category] = NSImage(cgImage: crop, size: rect.size)
            }
        }
        return images
    }

    private var artwork: NSImage? {
        guard !opaque, !(short && entry.category == .restart) else { return nil }
        return (scheme == .dark ? Self.dark : Self.light)[entry.category]
    }

    var body: some View {
        let style = entry.appearance
        let image = artwork
        let iconTint = entry.isResolved ? Color.secondary : style.tint
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                if let sender {
                    Text(sender).font(.title3.bold()).lineLimit(2).help(sender)
                }
                Text(entry.receivedAt.formatted(date: .abbreviated, time: .shortened)).font(.callout)
            }
            Spacer(minLength: 0)
            if image != nil {
                Color.clear.frame(width: short ? 132 : 166, height: 1)
            } else {
                Image(systemName: style.symbol).font(.system(size: short ? 26 : 43, weight: .medium))
                    .foregroundStyle(iconTint).padding(.trailing, 12)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(entry.category.title))
        .accessibilityValue(Text([sender, entry.receivedAt.formatted(date: .abbreviated, time: .shortened)]
            .compactMap { $0 }.joined(separator: ", ")))
        .padding(.horizontal, 20).padding(.vertical, short ? 4 : 9)
        .frame(maxWidth: .infinity, minHeight: short ? 60 : 105)
        .background {
            if scheme == .dark {
                LinearGradient(colors: [GraphiteInboxPalette.filterBottom, GraphiteInboxPalette.rail],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            } else {
                LinearGradient(colors: [.mint.opacity(0.22), .cyan.opacity(0.09), iconTint.opacity(entry.isResolved ? 0.08 : 0.18)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            }
            if let image {
                GeometryReader { proxy in
                    let size = proxy.size
                    let restart = entry.category == .restart
                    // Keep the full illustration height and crop spare horizontal space
                    // from both ends on narrower windows. Fade into the sender area.
                    let width = restart ? min(size.width, size.height * 5.6) : size.height * image.size.width / image.size.height
                    let overflow = max(0, width - size.width)
                    Image(nsImage: image).resizable().scaledToFill()
                        .frame(width: width, height: size.height).clipped()
                        .saturation(entry.isResolved ? 0.35 : 1)
                        .mask(LinearGradient(colors: [.clear, .black, .black, .black],
                                             startPoint: .leading, endPoint: .trailing))
                        .offset(x: size.width - width + overflow * 0.45)
                }
                LinearGradient(stops: [.init(color: surface.opacity(0.72), location: 0),
                                       .init(color: surface.opacity(0.62), location: 0.34),
                                       .init(color: .clear, location: entry.category == .restart ? 0.69 : 0.53)],
                               startPoint: .leading, endPoint: .trailing)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}
