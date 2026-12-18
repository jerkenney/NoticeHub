
import Foundation
import SQLite3

public enum ManagedUpdatesSnapshot: Equatable, Sendable {
    case available([String])
    case unavailable
}

public enum ManagedUpdatesReader {
    public static let addigyDatabasePath = "/Library/Addigy/ansible/prebuilt-apps/state.db"

    public static func read(databasePath: String = addigyDatabasePath) -> ManagedUpdatesSnapshot {
        var database: OpaquePointer?
        let opened = sqlite3_open_v2(databasePath, &database, SQLITE_OPEN_READONLY | SQLITE_OPEN_PRIVATECACHE, nil)
        defer { if let database { sqlite3_close(database) } }
        guard opened == SQLITE_OK, let database else { return .unavailable }
        sqlite3_busy_timeout(database, 250)
        var statement: OpaquePointer?
        let query = """
            SELECT DISTINCT trim(app_name)
            FROM prebuilt_apps WHERE upper(trim(status)) = 'PENDING'
            ORDER BY 1 COLLATE NOCASE
            """
        guard sqlite3_prepare_v2(database, query, -1, &statement, nil) == SQLITE_OK,
              let statement else { return .unavailable }
        defer { sqlite3_finalize(statement) }

        var names: [String] = []
        var seen = Set<String>()
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_DONE: return .available(names)
            case SQLITE_ROW:
                guard let value = sqlite3_column_text(statement, 0) else { return .unavailable }
                let name = String(cString: value).trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty, name.count <= 250,
                      !name.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) })
                else { return .unavailable }
                if seen.insert(name.lowercased()).inserted { names.append(name) }
            default: return .unavailable
            }
        }
    }
}
