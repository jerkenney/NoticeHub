import Foundation
import AlertCore
import AlertTransport

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments == ["unread-count"] {
    guard getuid() != 0, geteuid() != 0 else {
        fputs("Run unread-count as the target user.\n", stderr)
        exit(4)
    }
    let history = NoticeHistory(homeDirectory: FileManager.default.homeDirectoryForCurrentUser,
                                bundleIdentifier: "com.cletechguy.noticehub")
    do {
        print(NoticeHistory.unreadCount(in: try history.entries()))
        exit(0)
    } catch {
        fputs("Notice history could not be read.\n", stderr)
        exit(5)
    }
}

let usage = CommandArguments.usage
do {
    let command = try CommandArguments.parse(arguments)
    _ = try command.encoded()
    guard getuid() == 0, geteuid() == 0 else { fputs("This helper must run as root (Addigy or sudo).\n", stderr); exit(4) }
    let uid = try SecureQueue.consoleUser()
    let request = try SecureQueue.submit(command, userID: uid)
    // Wake only the fixed, installed user-session agent. No payload enters launchctl.
    let process = Process(); process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
    process.arguments = ["kickstart", "gui/\(uid)/com.cletechguy.noticehub.agent"]
    do { try process.run(); process.waitUntilExit() }
    catch { fputs("Queued, but launchctl could not run. Check installation.\n", stderr); exit(5) }
    guard process.terminationStatus == 0 else {
        fputs("Queued, but agent could not be started. Check installation; request expires in 5 minutes.\n", stderr)
        exit(5)
    }
    print("Queued request \(request.uuidString) for UID \(uid); not proof of notification delivery.")
} catch QueueError.noConsoleUser {
    fputs("No eligible active console user; retry after login.\n", stderr); exit(3)
} catch is QueueError {
    fputs("Queue rejected request. Check root ownership, permissions, capacity and installation.\n", stderr); exit(5)
} catch { fputs("Invalid request. \(usage)\n", stderr); exit(2) }
