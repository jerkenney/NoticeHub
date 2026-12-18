import AppKit
import Combine
import SwiftUI
import AlertCore

extension NoticeCategory {
    var title: String {
        switch self {
        case .systemDown: return "System down"
        case .systemUp: return "System up"
        case .update: return "Software update"
        default: return rawValue.capitalized
        }
    }

    var appearance: (symbol: String, tint: Color) {
        switch self {
        case .systemDown: return ("wifi.exclamationmark", .red)
        case .systemUp: return ("checkmark.circle", .green)
        case .restart: return ("arrow.clockwise", .blue)
        case .update: return ("arrow.down.circle", .blue)
        case .security: return ("shield", .pink)
        case .maintenance: return ("wrench", .orange)
        case .success: return ("checkmark.icloud", .green)
        case .general: return ("bell", .blue)
        }
    }
}

extension NoticeEntry {
    var appearance: (symbol: String, tint: Color) {
        if category == .general && alert.showSeverity && alert.severity != .info {
            return ("exclamationmark.triangle", alert.severity == .urgent ? .red : .orange)
        }
        return category.appearance
    }
}

enum GraphiteInboxPalette {
    private static func color(_ rgb: UInt32) -> Color {
        Color(.sRGB, red: Double((rgb >> 16) & 255) / 255, green: Double((rgb >> 8) & 255) / 255,
              blue: Double(rgb & 255) / 255, opacity: 1)
    }

    static let shell = color(0x26272c)
    static let shellHighlight = color(0x303137)
    static let rail = color(0x222329)
    static let card = color(0x31333a)
    static let preview = color(0x1b1c21)
    static let filterTop = color(0x3c3e44)
    static let filterBottom = color(0x32343a)
}

private struct WindowGlass: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .underWindowBackground
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

private extension View {
    @ViewBuilder func inboxGlass<S: Shape>(_ shape: S, opaque: Bool) -> some View {
        if opaque {
            background(Color(nsColor: .controlBackgroundColor), in: shape)
        } else if #available(macOS 26, *) {
            glassEffect(.regular, in: shape)
        } else {
            background(.thinMaterial, in: shape)
        }
    }
}

@MainActor
struct NoticeHubGlassInbox: View {
    @ObservedObject var model: NoticeHistoryWindow
    var exactOpen: AnyPublisher<Void, Never> = Empty<Void, Never>().eraseToAnyPublisher()
    @Environment(\.accessibilityReduceTransparency) private var reduced
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var scheme
    @State private var filter = NoticeFilter()
    @State private var showingFilters = false
    @State private var actionFailed = false
    @FocusState private var focused: String?
    private var dark: Bool { scheme == .dark }
    private var opaque: Bool { reduced || contrast == .increased }
    private var surface: Color { dark ? GraphiteInboxPalette.preview : .white }
    private var panelEdge: Color { .white.opacity(dark ? (opaque ? 0.32 : 0.16) : 0.85) }

    @ViewBuilder private var filterSurface: some View {
        if dark {
            let shape = Capsule()
            if opaque {
                shape.fill(GraphiteInboxPalette.card)
                    .overlay(shape.strokeBorder(.white.opacity(0.32)))
            } else {
                shape.fill(LinearGradient(colors: [GraphiteInboxPalette.filterTop, GraphiteInboxPalette.filterBottom],
                                          startPoint: .top, endPoint: .bottom))
                    .overlay(shape.strokeBorder(.white.opacity(0.15)))
            }
        } else {
            Color.clear.inboxGlass(Capsule(), opaque: opaque)
        }
    }
    private var secondaryInk: Color { Color.primary.opacity(opaque ? 1 : 0.73) }
    private var selection: NoticeEntry? { model.entries.first { $0.id == model.selection } }

    private var visible: [NoticeEntry] { model.entries.filter(filter.matches) }

    private var filterLabel: String {
        let labels = [filter.status == .all ? nil : filter.status.rawValue, filter.category?.title].compactMap { $0 }
        return labels.isEmpty ? "Filter" : labels.joined(separator: " · ")
    }

    private var filterButton: some View {
        Button { showingFilters.toggle() } label: {
            HStack(spacing: 8) {
                Image(systemName: filter == NoticeFilter() ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                    .font(.title3).foregroundStyle(Color.blue)
                Text(filterLabel).font(.headline).lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.down").font(.caption.bold())
            }
            .padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: 40)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .background { filterSurface }
        .accessibilityLabel("Filter notices")
        .accessibilityValue(filter == NoticeFilter() ? "All notices" : filterLabel)
        .padding(.horizontal, 6)
        .popover(isPresented: $showingFilters, arrowEdge: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text("Status").font(.headline)
                        Spacer()
                        Button("Reset") { filter = NoticeFilter() }.disabled(filter == NoticeFilter())
                    }.padding(.bottom, 4)
                    ForEach(NoticeFilter.Status.allCases, id: \.self) { status in
                        option(status.rawValue, selected: filter.status == status) { filter.status = status }
                    }
                    Divider().padding(.vertical, 5)
                    Text("Message type").font(.headline).padding(.bottom, 4)
                    option("All types", selected: filter.category == nil) { filter.category = nil }
                    ForEach(NoticeCategory.allCases, id: \.self) { category in
                        option(category.title, selected: filter.category == category) { filter.category = category }
                    }
                }.padding(14)
            }.frame(width: 238, height: 450)
        }
        .onChange(of: filter) { _ in
            if let selection, !filter.matches(selection) { model.selection = nil }
        }
    }

    private func option(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Image(systemName: "checkmark").opacity(selected ? 1 : 0).accessibilityHidden(true)
                Text(title)
                Spacer()
            }.padding(.horizontal, 8).frame(height: 27)
                .background(Color.blue.opacity(selected ? 0.16 : 0), in: RoundedRectangle(cornerRadius: 7))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
    }

    var body: some View {
        GeometryReader { size in
            VStack(spacing: 10) {
                if let issue = model.issue {
                    Label(issue, systemImage: "info.circle").padding(.horizontal)
                }
                HStack(spacing: 12) {
                    sidebar.frame(width: min(345, max(243, size.size.width * 0.34)))
                    Group {
                        if let entry = selection {
                            if entry.id == ManagedUpdateNotice.id {
                                managedUpdatesDetail(entry, short: size.size.height < 470)
                            } else {
                                detail(entry, short: size.size.height < 470)
                            }
                        } else {
                            VStack(spacing: 12) {
                                Image(systemName: "tray").font(.largeTitle).foregroundStyle(.blue)
                                Text(model.entries.isEmpty ? "No notices yet" : "Select a notice")
                                    .font(.title2.bold())
                                Text(model.entries.isEmpty ? "New IT notices will appear here." : "Choose a notice on the left to read it here.")
                                    .foregroundStyle(secondaryInk)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(surface.opacity(dark || opaque ? 1 : 0.84), in: RoundedRectangle(cornerRadius: 25))
                    .overlay(RoundedRectangle(cornerRadius: 25).stroke(panelEdge))
                }
            }
            .padding(12)
        }
        .background {
            ZStack {
                if !opaque { WindowGlass() }
                if dark {
                    if opaque {
                        GraphiteInboxPalette.shell
                    } else {
                        LinearGradient(colors: [GraphiteInboxPalette.shellHighlight, GraphiteInboxPalette.shell],
                                       startPoint: .topLeading, endPoint: .bottomTrailing).opacity(0.98)
                    }
                } else {
                    surface.opacity(opaque ? 1 : 0.55)
                    LinearGradient(colors: [.mint.opacity(0.24), .cyan.opacity(0.09), .blue.opacity(0.23)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                }
            }.ignoresSafeArea()
        }
        .tint(.blue)
        .onChange(of: selection?.alert) { _ in actionFailed = false }
        .onChange(of: model.managedUpdates) { _ in actionFailed = false }

    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                if let icon = model.logoPNG.flatMap({ NSImage(data: $0) }) ??
                    Bundle.main.url(forResource: "NoticeHub", withExtension: "icns").flatMap({ NSImage(contentsOf: $0) }) {
                    Image(nsImage: icon).resizable().scaledToFit().frame(width: 58, height: 58)
                        .accessibilityHidden(true)
                } else { Image(systemName: "bell").font(.largeTitle) }
                VStack(alignment: .leading, spacing: 3) {
                    Text("IT Notices").font(.title.bold()).accessibilityAddTraits(.isHeader)
                    let count = NoticeHistory.unreadCount(in: model.entries)
                    Text(count == 0 ? "No unread notices" : "\(count) unread").foregroundStyle(secondaryInk)
                }
            }.padding(.leading, 6)
            filterButton

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 7) {
                        if visible.isEmpty {
                            Text(filter == NoticeFilter() ? "No notices" : "No matching notices")
                                .padding().frame(maxWidth: .infinity)
                        }
                        ForEach(visible) { entry in
                            Button { model.select(entry.id) } label: { card(entry) }
                                .buttonStyle(.plain)
                                .focused($focused, equals: entry.id)
                                .accessibilityLabel(rowTitle(entry))
                                .accessibilityValue(entry.isResolved ? summary(entry) : (entry.isUnread ? "Unread, " : "Read, ") + summary(entry))
                                .accessibilityAddTraits(entry.id == model.selection ? .isSelected : [])
                                .id(entry.id)
                        }
                    }.padding(5)
                }
                .onMoveCommand { direction in
                    guard direction == .down || direction == .up, !visible.isEmpty else { return }
                    let index = visible.firstIndex { $0.id == (focused ?? model.selection) }
                    let next = index.map { $0 + (direction == .down ? 1 : -1) } ?? 0
                    guard visible.indices.contains(next) else { return }
                    let id = visible[next].id
                    focused = id
                    proxy.scrollTo(id)
                    if filter.status != .unread { model.select(id) }
                }
                .onChange(of: model.selection) { id in if let id { proxy.scrollTo(id) } }
                .onAppear {
                    if let id = model.selection { proxy.scrollTo(id, anchor: .top) }
                }
                .onReceive(exactOpen) { _ in
                    showingFilters = false
                    filter = NoticeFilter()
                    actionFailed = false
                    if let id = model.selection {
                        DispatchQueue.main.async { proxy.scrollTo(id, anchor: .top) }
                    }
                }
            }
        }
        .padding(9)
        .background(dark ? GraphiteInboxPalette.rail : surface.opacity(opaque ? 1 : 0.36),
                    in: RoundedRectangle(cornerRadius: 25))
        .overlay(RoundedRectangle(cornerRadius: 25).stroke(panelEdge))
    }

    private func due(_ date: Date) -> String {
        let day = Calendar.current.isDateInToday(date) ? "today" : date.formatted(date: .abbreviated, time: .omitted)
        return "Due \(day) by \(date.formatted(date: .omitted, time: .shortened))"
    }

    private func summary(_ entry: NoticeEntry) -> String {
        if entry.isResolved { return "Resolved" }
        if let date = entry.alert.deadline { return due(date) }
        if entry.acknowledgedAt != nil { return "Acknowledged" }
        return entry.receivedAt.formatted(date: Calendar.current.isDateInToday(entry.receivedAt) ? .omitted : .abbreviated, time: .shortened)
    }

    private func rowTitle(_ entry: NoticeEntry) -> String {
        entry.id == ManagedUpdateNotice.id ? "Software Updates" : entry.alert.title
    }

    private func card(_ entry: NoticeEntry) -> some View {
        let active = entry.id == model.selection
        let shape = RoundedRectangle(cornerRadius: 15)
        let style = entry.appearance
        let iconTint = entry.isResolved ? secondaryInk : style.tint
        return HStack(spacing: 11) {
            Image(systemName: style.symbol).font(.system(size: 18, weight: .medium))
                .foregroundStyle(active ? .white : iconTint)
                .frame(width: 34, height: 34)
                .background((active ? Color.white : iconTint).opacity(entry.isResolved ? 0.11 : 0.16), in: RoundedRectangle(cornerRadius: 13))
            VStack(alignment: .leading, spacing: 3) {
                Text(rowTitle(entry)).font(.system(size: 16, weight: entry.isResolved ? .regular : (entry.isUnread || active ? .bold : .regular)))
                    .lineLimit(2).multilineTextAlignment(.leading)
                HStack(spacing: 5) {
                    if entry.isResolved {
                        Image(systemName: "checkmark.circle").accessibilityHidden(true)
                    } else {
                        if entry.isUnread { Circle().fill(Color.blue).frame(width: 9, height: 9) }
                        if entry.acknowledgedAt != nil { Image(systemName: "checkmark") }
                    }
                    Text(summary(entry)).multilineTextAlignment(.leading)
                }.foregroundStyle(active ? .white : secondaryInk)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10).padding(.vertical, 7).frame(minHeight: 60)
        .foregroundStyle(active ? Color.white : .primary)
        .background {
            if active {
                shape.fill(LinearGradient(colors: [Color(red: 0, green: 0.44, blue: 0.86), Color(red: 0, green: 0.25, blue: 0.64)], startPoint: .topLeading, endPoint: .bottomTrailing))
            } else {
                shape.fill(dark ? GraphiteInboxPalette.card : (opaque ? Color(nsColor: .controlBackgroundColor) : .white.opacity(0.48)))
            }
        }
        .overlay(shape.stroke(.white.opacity(active ? 0.65 : 0.13)))
        .shadow(color: active ? .blue.opacity(0.2) : .black.opacity(0.05), radius: 4, y: 2)
        .contentShape(shape)
        .animation(still ? nil : .easeOut(duration: 0.16), value: active)
    }

    private func managedUpdatesDetail(_ entry: NoticeEntry, short: Bool) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    NoticeBanner(entry: entry, sender: model.sender, short: short, opaque: opaque, surface: surface)
                    if entry.isResolved {
                        Text("This notice is resolved. Current update status is shown below.")
                            .font(.callout).foregroundStyle(secondaryInk)
                    }
                    switch model.managedUpdates {
                    case nil:
                        ProgressView("Checking for managed updates…")
                    case .available(let names) where names.isEmpty:
                        Text("No pending managed updates").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                        Text("Addigy isn’t reporting any pending managed updates right now.").foregroundStyle(secondaryInk)
                    case .available(let names):
                        Text(ManagedUpdateNotice.title).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                        Text("These apps have pending updates from your organization.").foregroundStyle(secondaryInk)
                        ForEach(names, id: \.self) { name in
                            Label(name, systemImage: "arrow.down.app")
                                .font(.headline)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(11)
                                .background(.blue.opacity(dark ? 0.23 : 0.09), in: RoundedRectangle(cornerRadius: 12))
                        }
                    case .unavailable:
                        Text("Update status unavailable").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                        Text("NoticeHub couldn’t read Addigy’s update status. Try refreshing or open Self Service.").foregroundStyle(secondaryInk)
                    }
                    if model.managedUpdates != nil, let checked = model.managedUpdatesCheckedAt {
                        Text("Checked \(checked.formatted(date: .abbreviated, time: .shortened))")
                            .font(.callout).foregroundStyle(secondaryInk)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(19)
            }
            Divider().padding(.horizontal)
            VStack(alignment: .leading, spacing: 8) {
                if actionFailed {
                    Text("Addigy Self Service couldn’t be opened on this Mac.").font(.callout)
                }
                HStack {
                    Button("Refresh") { model.refreshManagedUpdates() }.disabled(model.managedUpdates == nil)
                    Spacer(minLength: 8)
                    Button {
                        actionFailed = !NSWorkspace.shared.open(ManagedUpdateNotice.selfServiceURL)
                    } label: {
                        Label("Open Addigy Self Service", systemImage: "arrow.up.forward")
                    }.buttonStyle(.borderedProminent)
                }
            }.padding(16)
        }
        .id(entry.id)
    }

    private func detail(_ entry: NoticeEntry, short: Bool) -> some View {
        let alert = entry.alert
        let timing = [alert.deadline.map(due), alert.durationMinutes.map { "About \($0) minute" + ($0 == 1 ? "" : "s") }]
            .compactMap { $0 }.joined(separator: "  ·  ")
        return VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    NoticeBanner(entry: entry, sender: model.sender, short: short, opaque: opaque, surface: surface)
                    if alert.showSeverity {
                        Label(alert.subtitle, systemImage: alert.severity == .info ? "info.circle" : "exclamationmark.triangle")
                            .font(.headline)
                    }
                    Text(alert.title).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                    if !entry.isResolved && !timing.isEmpty {
                        Label(timing, systemImage: "clock").font(.system(size: 16, weight: .semibold))
                            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
                            .foregroundStyle(dark ? Color.white : Color(red: 0, green: 0.18, blue: 0.43))
                            .background(Color.blue.opacity(dark ? 0.32 : 0.13), in: RoundedRectangle(cornerRadius: 13))
                    }
                    Text(alert.message).font(.system(size: 17)).lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(19)
            }.id(entry.id)
            Divider().padding(.horizontal)
            footer(entry).padding(16)
        }
    }

    @ViewBuilder private func footer(_ entry: NoticeEntry) -> some View {
        if let time = entry.resolvedAt {
            Label("Resolved \(time.formatted(date: .abbreviated, time: .shortened))", systemImage: "checkmark.circle")
                .foregroundStyle(secondaryInk)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if let time = entry.acknowledgedAt {
            Label("Acknowledged \(time.formatted(date: .abbreviated, time: .shortened))", systemImage: "checkmark.circle.fill")
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            let update = entry.alert.action == .softwareUpdate
            let button = Button {
                if update {
                    actionFailed = !NSWorkspace.shared.open(AlertAction.softwareUpdateURL)
                } else { model.acknowledge(entry.alert) }
            } label: {
                Label(update ? "Open Software Update" : "Acknowledge", systemImage: update ? "arrow.up.forward" : "checkmark")
                    .font(.headline).fixedSize()
            }.controlSize(.large)
            HStack(spacing: 12) {
                if actionFailed {
                    Text("Open System Settings → General → Software Update.")
                } else if !update {
                    Text(entry.category == .restart ? "Acknowledging this notice won’t restart your Mac." : "Acknowledgment is saved on this Mac.")
                        .font(.callout).foregroundStyle(secondaryInk).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if #available(macOS 26, *), !opaque {
                    button.buttonStyle(.glassProminent)
                } else { button.buttonStyle(.borderedProminent) }
            }
        }
    }
}
