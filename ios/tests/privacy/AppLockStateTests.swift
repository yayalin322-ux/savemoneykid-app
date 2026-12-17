import XCTest
@testable import PrivacyCore

final class AppLockStateTests: XCTestCase {
    func testColdLaunchLocksOnlyWhenOptedIn() {
        XCTAssertFalse(AppLockState(enabled: false).shouldLock)
        XCTAssertTrue(AppLockState(enabled: true).shouldLock)
    }

    func testFailureDoesNotOpenAppAndSuccessGrantsGrace() throws {
        var lock = AppLockState(enabled: true)
        let first = try XCTUnwrap(lock.beginAttempt())
        XCTAssertNil(lock.beginAttempt())
        XCTAssertFalse(lock.finish(first, authenticated: false))
        XCTAssertTrue(lock.shouldLock)
        let next = try XCTUnwrap(lock.beginAttempt())
        XCTAssertTrue(lock.finish(next, authenticated: true))
        let now = ContinuousClock().now
        lock.enterBackground(at: now)
        XCTAssertNil(lock.beginAttempt())
        lock.enterForeground(at: now.advanced(by: .seconds(899)))
        XCTAssertFalse(lock.shouldLock)
    }

    func testExactBoundaryAndOverFifteenMinutes() throws {
        var lock = AppLockState(enabled: true)
        XCTAssertTrue(lock.finish(try XCTUnwrap(lock.beginAttempt()), authenticated: true))
        let now = ContinuousClock().now
        lock.enterBackground(at: now)
        lock.enterForeground(at: now.advanced(by: .seconds(900)))
        XCTAssertFalse(lock.shouldLock)
        let again = now.advanced(by: .seconds(1_000))
        lock.enterBackground(at: again)
        lock.enterForeground(at: again.advanced(by: .milliseconds(900_001)))
        XCTAssertTrue(lock.shouldLock)
    }

    func testInactiveOrDuplicateEventsDoNotExtendGrace() throws {
        var lock = AppLockState(enabled: true)
        XCTAssertTrue(lock.finish(try XCTUnwrap(lock.beginAttempt()), authenticated: true))
        let now = ContinuousClock().now
        lock.enterForeground(at: now)
        XCTAssertFalse(lock.shouldLock)
        lock.enterBackground(at: now)
        lock.enterBackground(at: now.advanced(by: .seconds(500)))
        lock.enterForeground(at: now.advanced(by: .seconds(901)))
        lock.enterForeground(at: now.advanced(by: .seconds(902)))
        XCTAssertTrue(lock.shouldLock)
    }

    func testLateResultAfterBackgroundCannotUnlockOrChangeSetting() throws {
        var lock = AppLockState(enabled: true)
        let old = try XCTUnwrap(lock.beginAttempt())
        let now = ContinuousClock().now
        lock.enterBackground(at: now)
        lock.enterForeground(at: now.advanced(by: .seconds(6)))
        let fresh = try XCTUnwrap(lock.beginAttempt())
        XCTAssertFalse(lock.finish(old, authenticated: true, setEnabled: false))
        XCTAssertTrue(lock.enabled)
        XCTAssertTrue(lock.shouldLock)
        XCTAssertEqual(lock.attempt, fresh)
        XCTAssertTrue(lock.finish(fresh, authenticated: true))
    }

    func testOptInAndOptOutRequireSuccessfulVerification() throws {
        var lock = AppLockState(enabled: false)
        let enable = try XCTUnwrap(lock.beginAttempt())
        XCTAssertFalse(lock.finish(enable, authenticated: false, setEnabled: true))
        XCTAssertFalse(lock.enabled)
        let verified = try XCTUnwrap(lock.beginAttempt())
        XCTAssertTrue(lock.finish(verified, authenticated: true, setEnabled: true))
        XCTAssertTrue(lock.enabled)
        XCTAssertFalse(lock.shouldLock)
        let disable = try XCTUnwrap(lock.beginAttempt())
        XCTAssertFalse(lock.finish(disable, authenticated: false, setEnabled: false))
        XCTAssertTrue(lock.enabled)
        let verifiedDisable = try XCTUnwrap(lock.beginAttempt())
        XCTAssertTrue(lock.finish(verifiedDisable, authenticated: true, setEnabled: false))
        let now = ContinuousClock().now
        lock.enterBackground(at: now)
        lock.enterForeground(at: now.advanced(by: .seconds(1_800)))
        XCTAssertFalse(lock.shouldLock)
    }
}
