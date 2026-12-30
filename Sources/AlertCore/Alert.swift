import Foundation

public enum Severity: String, Codable, CaseIterable { case info, warning, urgent }
public enum AlertAction: String, Codable { case acknowledge, softwareUpdate
    public static let softwareUpdateURL = URL(string: "x-apple.systempreferences:com.apple.Software-Update-Settings.extension")!
}
public enum NoticeCategory: String, Codable, CaseIterable {
    case general, restart, update, maintenance, security, success, systemDown, systemUp
}
public struct Alert: Codable, Equatable {
    public var id: String
    public var title: String
    public var message: String
    public static let maximumSummaryCharacters = 200
    public static let maximumSummaryUTF8Bytes = 800
    public var summary: String?
    public var notificationBody: String { summary ?? message }
    public var severity: Severity
    public var showSeverity: Bool
    // Older readers reject unknown category values for the entire history.
    // Encode availability as an optional refinement of a general notice.
    private enum Availability: String, Codable { case down, up }
    private var baseCategory: NoticeCategory?
    private var availability: Availability?
    public var category: NoticeCategory? {
        get {
            switch availability {
            case .down: return .systemDown
            case .up: return .systemUp
            case nil: return baseCategory
            }
        }
        set {
            switch newValue {
            case .systemDown: baseCategory = .general; availability = .down
            case .systemUp: baseCategory = .general; availability = .up
            default: baseCategory = newValue; availability = nil
            }
        }
    }
    public var deadline: Date?
    public var durationMinutes: Int?
    public var subtitle: String { showSeverity ? severity.rawValue.capitalized : "" }
    public var action: AlertAction
    public init(id: String, title: String, message: String, severity: Severity = .info, action: AlertAction = .acknowledge, showSeverity: Bool = false, summary: String? = nil) {
        self.id = id; self.title = title; self.message = message; self.severity = severity; self.action = action; self.showSeverity = showSeverity; self.summary = summary
    }
    private enum CodingKeys: String, CodingKey { case id, title, message, summary, severity, action, showSeverity, baseCategory = "category", availability, deadline, durationMinutes }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        message = try c.decode(String.self, forKey: .message)
        summary = try c.decodeIfPresent(String.self, forKey: .summary)
        severity = try c.decode(Severity.self, forKey: .severity)
        action = try c.decode(AlertAction.self, forKey: .action)
        baseCategory = try c.decodeIfPresent(NoticeCategory.self, forKey: .baseCategory)
        availability = try c.decodeIfPresent(Availability.self, forKey: .availability)
        guard baseCategory != .systemUp, baseCategory != .systemDown,
              availability == nil || baseCategory == .general else { throw InputError.invalid }
        deadline = try c.decodeIfPresent(Date.self, forKey: .deadline)
        durationMinutes = try c.decodeIfPresent(Int.self, forKey: .durationMinutes)
        // Old queued commands remain readable and use the new hidden default.
        showSeverity = c.contains(.showSeverity) ? try c.decode(Bool.self, forKey: .showSeverity) : false
    }
    public func validate() throws {
        if let summary {
            guard !summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  summary.count <= Self.maximumSummaryCharacters,
                  summary.utf8.count <= Self.maximumSummaryUTF8Bytes,
                  !summary.contains("\0") else { throw InputError.invalid }
        }
        if let durationMinutes, !(1...1440).contains(durationMinutes) { throw InputError.invalid }
        if let deadline, !(0...253402300799).contains(deadline.timeIntervalSince1970) { throw InputError.invalid }
        guard !id.isEmpty, id.utf8.count <= 128,
              id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || "-_.".contains($0)) }),
              !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              title.count <= 120, title.utf8.count <= 480,
              !message.isEmpty, message.count <= 2000, message.utf8.count <= 8000,
              !title.contains("\0"), !message.contains("\0") else { throw InputError.invalid }
    }
}
public enum InputError: Error { case invalid }
public struct Command: Codable, Equatable {
    public static let maximumBytes = 12000
    public enum Operation: String, Codable { case send, remove }
    public var version: Int = 1
    public var operation: Operation
    public var alert: Alert
    public init(operation: Operation, alert: Alert) { self.operation = operation; self.alert = alert }
    public func validate() throws { guard version == 1 else { throw InputError.invalid }; try alert.validate() }
    public func encoded() throws -> Data {
        try validate()
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(self)
        guard data.count <= Self.maximumBytes else { throw InputError.invalid }
        return data
    }
    public static func decode(_ data: Data) throws -> Command {
        guard data.count <= maximumBytes else { throw InputError.invalid }
        let command = try JSONDecoder().decode(Command.self, from: data)
        try command.validate(); return command
    }
}
