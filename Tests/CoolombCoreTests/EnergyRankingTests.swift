import XCTest
@testable import CoolombCore

final class EnergyRankingTests: XCTestCase {
    private let me: UInt32 = 501

    private func process(_ pid: Int32, _ impact: Double, _ path: String?, user: UInt32 = 501) -> ProcessEnergy {
        ProcessEnergy(pid: pid, userID: user, impact: impact, command: "command", path: path)
    }

    private func rank(_ processes: [ProcessEnergy]) -> [EnergyConsumer] {
        EnergyRanking.consumers(from: processes, userID: me, ownPID: 1)
    }

    func testReadsOnlyTheLastSample() {
        let output = """
        Processes: 2 total
        PID    UID  POWER COMMAND
        10     501  900.0 stale

        Processes: 2 total
        PID    UID  POWER COMMAND
        11     501  12.5  Google Chrome He
        0*     0    3.0   kernel_task
        """
        XCTAssertEqual(ProcessEnergy.parse(topOutput: output), [
            ProcessEnergy(pid: 11, userID: 501, impact: 12.5, command: "Google Chrome He"),
            ProcessEnergy(pid: 0, userID: 0, impact: 3, command: "kernel_task")
        ])
    }

    func testUnreadableOutputGivesNothing() {
        XCTAssertEqual(ProcessEnergy.parse(topOutput: "top: error"), [])
    }

    func testAddsHelpersToTheirApp() {
        let chrome = "/Applications/Google Chrome.app"
        let ranked = rank([
            process(20, 5, "\(chrome)/Contents/MacOS/Google Chrome"),
            process(21, 30, "\(chrome)/Contents/Frameworks/F/Helpers/Google Chrome Helper.app/Contents/MacOS/Google Chrome Helper"),
            process(22, 20, "/opt/homebrew/bin/node")
        ])
        XCTAssertEqual(ranked.map(\.name), ["Google Chrome", "node"])
        XCTAssertEqual(ranked.map(\.impact), [35, 20])
    }

    func testLeavesOutIdleProcesses() {
        XCTAssertEqual(rank([process(20, 0.9, "/opt/homebrew/bin/node")]), [])
    }

    func testCompilersInsideXcodeAreNotXcode() {
        let compiler = "/Applications/Xcode.app/Contents/Developer/Toolchains/T/usr/bin/swift-frontend"
        XCTAssertEqual(rank([process(20, 50, compiler)]).map(\.name), ["swift-frontend"])
    }

    func testPartsOfMacOSCannotBeQuit() {
        for path in ["/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder", "/usr/libexec/logd", nil] {
            XCTAssertEqual(rank([process(20, 50, path)]).map(\.canQuit), [false], path ?? "no path")
        }
    }

    func testOrdinaryAppsCanBeQuit() {
        for path in [
            "/System/Applications/Mail.app/Contents/MacOS/Mail",
            "/System/Volumes/Preboot/Cryptexes/App/System/Applications/Safari.app/Contents/MacOS/Safari",
            "/Applications/Slack.app/Contents/MacOS/Slack", "/opt/homebrew/bin/node"
        ] {
            XCTAssertEqual(rank([process(20, 50, path)]).map(\.canQuit), [true], path)
        }
    }

    func testOtherUsersProcessesAndCoolombItselfCannotBeQuit() {
        XCTAssertEqual(rank([process(20, 50, "/opt/tool", user: 0)]).map(\.canQuit), [false])
        XCTAssertEqual(rank([process(1, 50, "/Applications/Coolomb.app/Contents/MacOS/Coolomb")]).map(\.canQuit), [false])
    }
}
