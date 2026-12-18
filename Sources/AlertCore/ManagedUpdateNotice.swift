import Foundation

public enum ManagedUpdateNotice {
    public static let id = "noticehub.local.managed-updates"
    public static let categoryID = "noticehub.managed-updates"
    public static let viewActionID = "noticehub.view-managed-updates"
    public static let title = "App updates are available"
    public static let summary = "Review pending managed app updates."
    public static let selfServiceURL = URL(string: "sss://to-install-software")!

    /// This immutable payload gives all deliveries a stable destination as the live list changes.
    public static var alert: Alert {
        var alert = Alert(id: id, title: title, message: summary)
        alert.category = .update
        return alert
    }
}

public struct ManagedUpdateCheckSlot: Equatable, Sendable {
    public let day: String
    public let hour: Int
    public var key: String { "\(day)/\(hour)" }

    public static func current(at date: Date, calendar: Calendar = .autoupdatingCurrent) -> Self? {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = calendar.timeZone
        let parts = local.dateComponents([.year, .month, .day, .hour], from: date)
        guard let year = parts.year, let month = parts.month, let day = parts.day, let hour = parts.hour
        else { return nil }
        switch hour {
        case 9..<13: return Self(day: "\(year)-\(month)-\(day)", hour: 9)
        case 13..<17: return Self(day: "\(year)-\(month)-\(day)", hour: 13)
        default: return nil
        }
    }

    public func mayNotify(for snapshot: ManagedUpdatesSnapshot, alreadyNotified: [String]) -> Bool {
        guard case .available(let names) = snapshot, !names.isEmpty else { return false }
        return !alreadyNotified.contains(day)
    }
}
