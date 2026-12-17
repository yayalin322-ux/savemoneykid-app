import Foundation
import XCTest
@testable import PrivacyCore

final class AppPasscodePolicyTests: XCTestCase {
    func testSixASCIIDigitsAndRejectsTrivialSetup() {
        XCTAssertFalse(AppPasscodePolicy.valid("12345"))
        XCTAssertFalse(AppPasscodePolicy.valid("１２３４５６"))
        XCTAssertFalse(AppPasscodePolicy.eligibleForSetup("000000"))
        XCTAssertFalse(AppPasscodePolicy.eligibleForSetup("789012"))
        XCTAssertFalse(AppPasscodePolicy.eligibleForSetup("654321"))
        XCTAssertTrue(AppPasscodePolicy.eligibleForSetup("519203"))
    }

    func testBackoffStartsAtFifthFailureAndSurvivesEncoding() throws {
        let now = Date(timeIntervalSince1970: 1_000)
        var attempts = AppPasscodePolicy.Attempts()
        for _ in 0..<4 { attempts.recordFailure(now: now) }
        XCTAssertEqual(attempts.remaining(now: now), 0)
        attempts.recordFailure(now: now)
        XCTAssertEqual(attempts.remaining(now: now), 30)
        attempts.recordFailure(now: now + 1)
        XCTAssertEqual(attempts.failures, 5)
        let loaded = try JSONDecoder().decode(AppPasscodePolicy.Attempts.self, from: JSONEncoder().encode(attempts))
        XCTAssertEqual(loaded.remaining(now: now + 12), 18)
        attempts.recordFailure(now: now + 30)
        XCTAssertEqual(attempts.remaining(now: now + 30), 60)
        XCTAssertEqual(AppPasscodePolicy.Attempts().remaining(now: now), 0)
    }
}
