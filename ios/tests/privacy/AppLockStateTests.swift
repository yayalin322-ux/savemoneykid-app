import XCTest
@testable import PrivacyCore

final class AppLockStateTests: XCTestCase {
    func testColdLaunchLocksOnlyWhenOptedIn() {
        XCTAssertFalse(AppLockState(enabled: false).shouldLock)
        XCTAssertTrue(AppLockState(enabled: true).shouldLock)
    }

    func testFailureDoesNotOpenAppAndSuccessGrantsUntilBackground() throws {
        var lock = AppLockState(enabled: true)
        let first = try XCTUnwrap(lock.beginAttempt())
        XCTAssertNil(lock.beginAttempt())
        XCTAssertFalse(lock.finish(first, authenticated: false))
        XCTAssertTrue(lock.shouldLock)
        let next = try XCTUnwrap(lock.beginAttempt())
        XCTAssertTrue(lock.finish(next, authenticated: true))
        XCTAssertFalse(lock.shouldLock)
        lock.lockForBackground()
        XCTAssertTrue(lock.shouldLock)
    }

    func testLateResultAfterBackgroundCannotUnlockOrChangeSetting() throws {
        var lock = AppLockState(enabled: true)
        let old = try XCTUnwrap(lock.beginAttempt())
        lock.lockForBackground()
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
        lock.lockForBackground()
        XCTAssertFalse(lock.shouldLock)
    }
}
