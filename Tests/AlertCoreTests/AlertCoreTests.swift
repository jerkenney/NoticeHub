import XCTest
@testable import AlertCore
final class AlertCoreTests: XCTestCase {
    func testRoundTrip() throws {
        let alert = Alert(id: "update-1", title: "Update & review", message: "Unicode ✅ + & ?", severity: .warning, action: .softwareUpdate)
        let command = Command(operation: .send, alert: alert)
        XCTAssertEqual(try Command.decode(command.encoded()), command)
        XCTAssertEqual(try command.encoded(), try command.encoded())
    }
    func testRejectsUnsafeID() { XCTAssertThrowsError(try Alert(id: "../../bad", title: "Title", message: "Body").validate()) }
    func testRejectsOversizeMessage() { XCTAssertThrowsError(try Alert(id: "safe", title: "Title", message: String(repeating: "x", count: 2001)).validate()) }
    func testRejectsExcessiveUTF8AndNUL() {
        XCTAssertThrowsError(try Alert(id: "safe", title: "Title", message: String(repeating: "a\u{301}", count: 2000) + String(repeating: "\u{301}", count: 4000)).validate())
        XCTAssertThrowsError(try Alert(id: "safe", title: "Title", message: "a\0b").validate())
    }
    func testRejectsUnknownVersion() throws {
        var command = Command(operation: .send, alert: Alert(id: "safe", title: "Title", message: "Body")); command.version = 2
        XCTAssertThrowsError(try Command.decode(JSONEncoder().encode(command)))
    }
    func testRejectsShellActionAndUnknownOperation() {
        let json = #"{"version":1,"operation":"send","alert":{"id":"safe","title":"Title","message":"Body","severity":"info","action":"shell"}}"#
        XCTAssertThrowsError(try Command.decode(Data(json.utf8)))
        XCTAssertThrowsError(try Command.decode(Data(json.replacingOccurrences(of: "shell", with: "acknowledge").replacingOccurrences(of: "send", with: "execute").utf8)))
    }
    func testRejectsOversizedEscapedEncoding() {
        let command = Command(operation: .send, alert: Alert(id: "safe", title: "Title", message: String(repeating: "\u{1}", count: 2000)))
        XCTAssertThrowsError(try command.encoded())
    }
    func testRejectsLegacyURLAndOversizedData() {
        XCTAssertThrowsError(try Command.decode(Data("noticehub-cli://command?payload=e30=".utf8)))
        XCTAssertThrowsError(try Command.decode(Data(repeating: 32, count: Command.maximumBytes + 1)))
    }
}
