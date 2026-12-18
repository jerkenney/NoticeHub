import XCTest
import AlertCore

final class InboxTests: XCTestCase {
    let args = ["send", "pilot", "Restart", "Save your work"]
    func testTiming() throws {
        let command = try CommandArguments.parse(args + ["--category", "restart", "--due", "2026-12-17T17:00:00-05:00", "--minutes", "10"])
        XCTAssertEqual(command.alert.category, .restart)
        XCTAssertEqual(command.alert.durationMinutes, 10)
        XCTAssertNotNil(command.alert.deadline)
        XCTAssertEqual(try Command.decode(command.encoded()), command)
        for flags in [["--due","soon"],["--minutes","0"],["--minutes","1441"],["--category","bad"],["--minutes","3","--minutes","4"]] {
            XCTAssertThrowsError(try CommandArguments.parse(args + flags))
        }
    }

    func testAcknowledgment() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let history = NoticeHistory(file: dir.appendingPathComponent("history.json"))
        let alert = try CommandArguments.parse(args).alert
        try history.record(alert)
        try history.markRead(alert)
        XCTAssertNil(try history.exact(alert)?.acknowledgedAt)
        try history.acknowledge(alert)
        XCTAssertNotNil(try history.exact(alert)?.acknowledgedAt)
        var replacement = alert
        replacement.message = "Revision"
        try history.record(replacement)
        XCTAssertThrowsError(try history.acknowledge(alert))
        XCTAssertNil(try history.exact(replacement)?.acknowledgedAt)
        try history.acknowledge(replacement)
        XCTAssertEqual(try history.exact(replacement)?.isUnread, false)
    }
}

extension InboxTests {
    func testStatusAndTypeFilters() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let history = NoticeHistory(file: dir.appendingPathComponent("history.json"))
        for category in NoticeCategory.allCases {
            let command = try CommandArguments.parse(["send", category.rawValue, "Notice", "Message", "--category", category.rawValue])
            let encoded = try command.encoded()
            if category == .systemDown || category == .systemUp {
                let json = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
                let payload = try XCTUnwrap(json["alert"] as? [String: Any])
                XCTAssertEqual(payload["category"] as? String, "general")
                XCTAssertEqual(payload["availability"] as? String, category == .systemUp ? "up" : "down")
            }
            try history.record(Command.decode(encoded).alert)
        }
        let down = NoticeFilter(status: .unread, category: .systemDown)
        let up = NoticeFilter(status: .acknowledged, category: .systemUp)
        XCTAssertEqual(try history.entries().filter(down.matches).map(\.id), ["systemDown"])
        XCTAssertTrue(try history.entries().filter(up.matches).isEmpty)
        let all = try history.entries()
        try history.acknowledge(XCTUnwrap(all.first { $0.id == "systemUp" }).alert)
        try history.markRead(XCTUnwrap(all.first { $0.id == "systemDown" }).alert)
        XCTAssertEqual(try history.entries().filter(up.matches).map(\.id), ["systemUp"])
        XCTAssertTrue(try history.entries().filter(down.matches).isEmpty)
        XCTAssertEqual(try history.entries().filter(NoticeFilter().matches).count, all.count)
    }

    func testLegacyCategories() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let history = NoticeHistory(file: dir.appendingPathComponent("history.json"))
        try history.record(CommandArguments.parse(args).alert)
        try history.record(CommandArguments.parse(["send", "update", "Update", "Message", "info", "softwareUpdate"]).alert)
        XCTAssertEqual(try history.entries().map(\.category), [.update, .general])
    }
}
