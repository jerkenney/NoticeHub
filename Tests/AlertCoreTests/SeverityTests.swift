import XCTest
@testable import AlertCore

final class SeverityTests: XCTestCase {
    let base = ["send", "test-042", "Title", "Description"]
    func testExistingCommandsHideSeverity() throws {
        for suffix in [[], ["warning"], ["urgent", "softwareUpdate"]] {
            let command = try CommandArguments.parse(base + suffix)
            XCTAssertFalse(command.alert.showSeverity)
            XCTAssertEqual(command.alert.subtitle, "")
        }
        XCTAssertEqual(try CommandArguments.parse(["remove", "test-042"]).operation, .remove)
    }
    func testFlagShowsEachSeverity() throws {
        for severity in Severity.allCases {
            let command = try CommandArguments.parse(base + [severity.rawValue, "acknowledge", "--show-severity"])
            XCTAssertEqual(command.alert.subtitle, severity.rawValue.capitalized)
            XCTAssertEqual(try Command.decode(command.encoded()), command)
        }
        XCTAssertEqual(try CommandArguments.parse(base + ["--show-severity"]).alert.subtitle, "Info")
        XCTAssertEqual(try CommandArguments.parse(base + ["warning", "--show-severity"]).alert.subtitle, "Warning")
    }
    func testRejectsMalformedFlags() {
        for args in [base + ["--show-severity", "warning"], base + ["--show-severity", "--show-severity"],
                     base + ["--unknown"], ["remove", "test-042", "--show-severity"]] {
            XCTAssertThrowsError(try CommandArguments.parse(args))
        }
    }
    func testLiteralMessageIsNotParsedAsFlag() throws {
        let command = try CommandArguments.parse(["send", "id", "Title", "--show-severity"])
        XCTAssertEqual(command.alert.message, "--show-severity")
        XCTAssertFalse(command.alert.showSeverity)
    }
    func testLegacyJSONDefaultsHiddenAndWrongTypesFail() throws {
        let old = #"{"version":1,"operation":"send","alert":{"id":"id","title":"Title","message":"Body","severity":"warning","action":"acknowledge"}}"#
        XCTAssertEqual(try Command.decode(Data(old.utf8)).alert.subtitle, "")
        for value in ["null", "\"true\"", "1"] {
            let invalid = old.replacingOccurrences(of: "\"action\":", with: "\"showSeverity\":\(value),\"action\":")
            XCTAssertThrowsError(try Command.decode(Data(invalid.utf8)))
        }
    }
    func testVisibilityChangesDeduplicationPayload() throws {
        let hidden = try CommandArguments.parse(base)
        let shown = try CommandArguments.parse(base + ["--show-severity"])
        XCTAssertEqual(hidden.alert.id, shown.alert.id)
        XCTAssertNotEqual(try hidden.encoded(), try shown.encoded())
        XCTAssertEqual(try shown.encoded(), try CommandArguments.parse(base + ["--show-severity"]).encoded())
    }
}
