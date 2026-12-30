import Foundation

/// Positional compatibility is preserved; optional display flags follow positional arguments.
public enum CommandArguments {
    public static let usage = "Usage: noticehub-cli send ID TITLE MESSAGE [info|warning|urgent] [acknowledge|softwareUpdate] [--summary TEXT] [--show-severity] [--category general|restart|update|maintenance|security|success|systemDown|systemUp] [--due ISO8601] [--minutes 1...1440] | remove ID"
    public static func parse(_ arguments: [String]) throws -> Command {
        var args = arguments
        guard let verb = args.first else { throw InputError.invalid }
        var options: [String:String] = [:]
        if verb == "send", let start = args.indices.first(where: { $0 >= 4 && args[$0].hasPrefix("--") }) {
            var rest = args[start...]
            args.removeSubrange(start...)
            while let flag = rest.popFirst() {
                guard options[flag] == nil else { throw InputError.invalid }
                if flag == "--show-severity" { options[flag] = "true"; continue }
                guard ["--category", "--due", "--minutes", "--summary"].contains(flag),
                      let value = rest.popFirst(), !value.hasPrefix("--") else { throw InputError.invalid }
                options[flag] = value
            }
        }
        let command: Command
        if verb == "send", (4...6).contains(args.count) {
            guard let severity = Severity(rawValue: args.count > 4 ? args[4] : "info"),
                  let action = AlertAction(rawValue: args.count > 5 ? args[5] : "acknowledge") else { throw InputError.invalid }
            var alert = Alert(id: args[1], title: args[2], message: args[3], severity: severity, action: action, showSeverity: options["--show-severity"] != nil, summary: options["--summary"])
            if let value = options["--category"] {
                guard let category = NoticeCategory(rawValue: value) else { throw InputError.invalid }
                alert.category = category
            }
            if let value = options["--due"] {
                guard value.range(of: #"^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(Z|[+-][0-9]{2}:[0-9]{2})$"#, options: .regularExpression) != nil,
                      let date = ISO8601DateFormatter().date(from: value) else { throw InputError.invalid }
                alert.deadline = date
            }
            if let value = options["--minutes"] {
                guard let minutes = Int(value) else { throw InputError.invalid }
                alert.durationMinutes = minutes
            }
            command = Command(operation: .send, alert: alert)
        } else if verb == "remove", args.count == 2 {
            command = Command(operation: .remove, alert: Alert(id: args[1], title: "Remove", message: "Remove"))
        } else { throw InputError.invalid }
        try command.validate()
        return command
    }
}
