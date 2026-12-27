import XCTest
@testable import CoolombSystem

final class RunningProcessTests: XCTestCase {
    func testEndsAProcess() throws {
        let sleep = Process()
        sleep.executableURL = URL(fileURLWithPath: "/bin/sleep")
        sleep.arguments = ["30"]
        try sleep.run()
        defer { sleep.terminate() }

        let running = try XCTUnwrap(RunningProcess(pid: sleep.processIdentifier))
        XCTAssertTrue(running.isRunning)
        running.end(force: false)
        sleep.waitUntilExit()
        XCTAssertFalse(running.isRunning)
        XCTAssertEqual(sleep.terminationStatus, SIGTERM)
    }

    func testDoesNotOfferAnotherUsersProcess() {
        XCTAssertNil(RunningProcess(pid: 1))
    }
}
