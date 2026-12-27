import XCTest
@testable import CoolombCore

final class EnergyRankingTests: XCTestCase {
    private func process(_ pid: Int32, _ milliwatts: Double, _ path: String) -> ProcessEnergy {
        ProcessEnergy(pid: pid, milliwatts: milliwatts, path: path)
    }

    private func rank(_ processes: [ProcessEnergy]) -> [EnergyConsumer] {
        EnergyRanking.consumers(from: processes, ownPID: 1)
    }

    private func snapshot(at time: TimeInterval, _ joules: Double, startedAt: UInt64 = 7) -> EnergySnapshot {
        let usage = EnergySnapshot.Usage(startedAt: startedAt, nanojoules: UInt64(joules * 1e9), path: "/opt/tool")
        return EnergySnapshot(time: time, processes: [20: usage])
    }

    func testTurnsEnergyIntoPower() {
        // 4 joules in 2 seconds is 2 watts, or 2,000 mWh in an hour.
        XCTAssertEqual(snapshot(at: 12, 9).energy(since: [snapshot(at: 10, 5)]), [process(20, 2000, "/opt/tool")])
    }

    func testANewProcessWithAnOldNumberIsNotCompared() {
        XCTAssertEqual(snapshot(at: 12, 9, startedAt: 8).energy(since: [snapshot(at: 10, 5)]), [])
    }

    func testAProcessThatStartedLaterCountsFromItsFirstSnapshot() {
        let earlier = [EnergySnapshot(time: 0, processes: [:]), snapshot(at: 10, 5), snapshot(at: 11, 6)]
        XCTAssertEqual(snapshot(at: 12, 9).energy(since: earlier), [process(20, 2000, "/opt/tool")])
    }

    func testAddsHelpersToTheirApp() {
        let chrome = "/Applications/Google Chrome.app"
        let ranked = rank([
            process(20, 5, "\(chrome)/Contents/MacOS/Google Chrome"),
            process(21, 30, "\(chrome)/Contents/Frameworks/F/Helpers/Google Chrome Helper.app/Contents/MacOS/Google Chrome Helper"),
            process(22, 20, "/opt/homebrew/bin/node")
        ])
        XCTAssertEqual(ranked.map(\.name), ["Google Chrome", "node"])
        XCTAssertEqual(ranked.map(\.milliwatts), [35, 20])
    }

    func testLeavesOutIdleProcesses() {
        XCTAssertEqual(rank([process(20, 0, "/opt/homebrew/bin/node")]), [])
    }

    func testCompilersInsideXcodeAreNotXcode() {
        let compiler = "/Applications/Xcode.app/Contents/Developer/Toolchains/T/usr/bin/swift-frontend"
        XCTAssertEqual(rank([process(20, 50, compiler)]).map(\.name), ["swift-frontend"])
    }

    func testPartsOfMacOSCannotBeQuit() {
        for path in ["/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder", "/usr/libexec/logd"] {
            XCTAssertEqual(rank([process(20, 50, path)]).map(\.canQuit), [false], path)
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

    func testCoolombItselfCannotBeQuit() {
        XCTAssertEqual(rank([process(1, 50, "/Applications/Coolomb.app/Contents/MacOS/Coolomb")]).map(\.canQuit), [false])
    }
}
