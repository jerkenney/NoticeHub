import XCTest
import Darwin
import AlertCore
@testable import AlertTransport

final class AlertTransportTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    var command: Command { Command(operation: .send, alert: Alert(id: "safe", title: "Title", message: "Body")) }
    func testEnvelopeRoundTripAndTarget() throws {
        let envelope = Envelope(sequence: 1, userID: 501, command: command, now: now)
        let decoded = try Envelope.decode(envelope.encoded())
        try decoded.validate(userID: 501, now: now)
        XCTAssertEqual(decoded.command, command)
        XCTAssertThrowsError(try decoded.validate(userID: 502, now: now))
        XCTAssertThrowsError(try decoded.validate(userID: 501, now: now.addingTimeInterval(301)))
        XCTAssertThrowsError(try decoded.validate(userID: 501, now: now.addingTimeInterval(-10)))
    }
    func testEnvelopeCarriesSummaryAndFullDetailsForTargetUser() throws {
        let details = "Mail service is delayed.\n\nNext update at 3 p.m."
        let command = try CommandArguments.parse([
            "send", "incident-1", "Service disruption", details, "--summary", "Mail may be delayed."
        ])
        let written = try Envelope(sequence: 1, userID: 501, command: command, now: now).encoded()
        let received = try Envelope.decode(written)
        try received.validate(userID: 501, now: now)
        XCTAssertEqual(received.command.alert.notificationBody, "Mail may be delayed.")
        XCTAssertEqual(received.command.alert.message, details)
        XCTAssertEqual(try received.command.encoded(), try command.encoded())
    }
    func testRejectsTamperedEnvelopeFields() throws {
        let data = try Envelope(sequence: 1, userID: 501, command: command, now: now).encoded()
        let source = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        for (key, value) in [("version", 2), ("sequence", 0), ("userID", 0)] {
            var changed = source; changed[key] = value
            XCTAssertThrowsError(try Envelope.decode(JSONSerialization.data(withJSONObject: changed)).validate(userID: 501, now: now))
        }
        var changed = source; changed["expiresAt"] = now.addingTimeInterval(1000).timeIntervalSinceReferenceDate
        XCTAssertThrowsError(try Envelope.decode(JSONSerialization.data(withJSONObject: changed)).validate(userID: 501, now: now))
        XCTAssertThrowsError(try Envelope.decode(Data(repeating: 32, count: Envelope.maximumBytes + 1)))
    }
    func withFile(_ body: (Int32, String) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let path = folder.appendingPathComponent("file").path
        let fd = open(path, O_RDWR | O_CREAT | O_EXCL, 0o600)
        XCTAssertGreaterThanOrEqual(fd, 0); defer { close(fd) }
        try body(fd, path)
    }
    func testRejectsWritableOrWrongOwnerOrHardLinkedObjects() throws {
        try withFile { fd, path in
            try SecureQueue.check(fd, directory: false, owner: getuid())
            if getuid() != 0 { XCTAssertThrowsError(try SecureQueue.check(fd, directory: false)) }
            XCTAssertEqual(fchmod(fd, 0o666), 0)
            XCTAssertThrowsError(try SecureQueue.check(fd, directory: false, owner: getuid()))
            XCTAssertEqual(fchmod(fd, 0o600), 0)
            XCTAssertEqual(link(path, path + "-hardlink"), 0)
            XCTAssertThrowsError(try SecureQueue.check(fd, directory: false, owner: getuid()))
        }
    }
    func testRejectsSymlinkAndNonRegularFile() throws {
        try withFile { fd, path in
            XCTAssertThrowsError(try SecureQueue.check(fd, directory: true, owner: getuid()))
            XCTAssertEqual(symlink(path, path + "-link"), 0)
            let dir = open(URL(fileURLWithPath: path).deletingLastPathComponent().path, O_RDONLY | O_DIRECTORY)
            defer { close(dir) }
            XCTAssertThrowsError(try SecureQueue.readFile(dir, "file-link", limit: 10))
            XCTAssertEqual(mkfifo(path + "-fifo", 0o600), 0)
            XCTAssertThrowsError(try SecureQueue.readFile(dir, "file-fifo", limit: 10))
        }
    }
    func testBoundedFileRead() throws {
        try withFile { fd, path in
            let data = Data(repeating: 65, count: 20)
            XCTAssertEqual(data.withUnsafeBytes { Darwin.write(fd, $0.baseAddress!, $0.count) }, 20)
            let dir = open(URL(fileURLWithPath: path).deletingLastPathComponent().path, O_RDONLY | O_DIRECTORY)
            defer { close(dir) }
            XCTAssertEqual(try SecureQueue.readFile(dir, "file", limit: 20, owner: getuid()), data)
            XCTAssertThrowsError(try SecureQueue.readFile(dir, "file", limit: 19, owner: getuid()))
        }
    }
    func testRejectsExtendedACL() throws {
        try withFile { fd, path in
            let chmod = Process(); chmod.executableURL = URL(fileURLWithPath: "/bin/chmod")
            chmod.arguments = ["+a", "everyone allow write", path]
            try chmod.run(); chmod.waitUntilExit()
            XCTAssertEqual(chmod.terminationStatus, 0)
            XCTAssertThrowsError(try SecureQueue.check(fd, directory: false, owner: getuid()))
        }
    }
    func testUnprivilegedSubmitIsRejected() throws {
        guard getuid() != 0 else { throw XCTSkip("Requires ordinary user") }
        XCTAssertThrowsError(try SecureQueue.submit(command, userID: getuid())) { error in
            guard case QueueError.rootRequired = error else { return XCTFail("Wrong rejection: \(error)") }
        }
    }
}
