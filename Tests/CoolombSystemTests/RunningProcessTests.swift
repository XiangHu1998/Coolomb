import CoolombCore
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

    func testRefusesANumberThatPassedToAnotherProgram() throws {
        let running = getpid()
        let path = try XCTUnwrap(RunningProcess.path(of: running))
        XCTAssertNotNil(RunningProcess(ProcessEnergy(pid: running, milliwatts: 1, path: path)))
        XCTAssertNil(RunningProcess(ProcessEnergy(pid: running, milliwatts: 1, path: "/opt/tool/node")))
    }

    func testDoesNotOfferAnotherUsersProcess() {
        XCTAssertNil(RunningProcess(pid: 1))
    }
}
