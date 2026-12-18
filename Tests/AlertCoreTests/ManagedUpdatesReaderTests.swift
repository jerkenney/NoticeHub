
import Foundation
import SQLite3
import XCTest
@testable import AlertCore

final class ManagedUpdatesReaderTests: XCTestCase {
    private func withDatabase(_ statements: String, check: (String) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let path = folder.appendingPathComponent("state.db").path
        var database: OpaquePointer?
        let opened = sqlite3_open(path, &database)
        defer { if let database { sqlite3_close(database) } }
        XCTAssertEqual(opened, SQLITE_OK)
        XCTAssertEqual(sqlite3_exec(database, statements, nil, nil, nil), SQLITE_OK)
        try check(path)
    }

    func testMixedCasePendingAndDuplicateNames() throws {
        try withDatabase("""
            CREATE TABLE prebuilt_apps (app_name TEXT, status TEXT);
            INSERT INTO prebuilt_apps VALUES ('1Password','pending'), ('1Password','installed'),
            (' 1Password ',' PENDING '), ('Firefox','Pending'), ('Notion','installed'),
            ('Other','INSTALLING'), ('Example','FAILED');
            """) { XCTAssertEqual(ManagedUpdatesReader.read(databasePath: $0), .available(["1Password", "Firefox"])) }
    }

    func testClearedPendingAfterInstall() throws {
        try withDatabase("""
            CREATE TABLE prebuilt_apps (app_name TEXT, status TEXT);
            INSERT INTO prebuilt_apps VALUES ('1Password','PENDING');
            """) { path in
                XCTAssertEqual(ManagedUpdatesReader.read(databasePath: path), .available(["1Password"]))
                var writer: OpaquePointer?
                let opened = sqlite3_open(path, &writer)
                defer { if let writer { sqlite3_close(writer) } }
                XCTAssertEqual(opened, SQLITE_OK)
                XCTAssertEqual(sqlite3_exec(writer, "UPDATE prebuilt_apps SET status='installed'", nil, nil, nil), SQLITE_OK)
                XCTAssertEqual(ManagedUpdatesReader.read(databasePath: path), .available([]))
            }
    }

    func testMissingSchemaAndMissingFileAreUnavailable() throws {
        try withDatabase("CREATE TABLE different_schema (name TEXT);") {
            XCTAssertEqual(ManagedUpdatesReader.read(databasePath: $0), .unavailable)
            let missing = $0 + ".missing"
            XCTAssertEqual(ManagedUpdatesReader.read(databasePath: missing), .unavailable)
            XCTAssertFalse(FileManager.default.fileExists(atPath: missing))
        }
    }
}
