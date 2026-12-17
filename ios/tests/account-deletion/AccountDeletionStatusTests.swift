import Foundation
import XCTest
@testable import DeletionCore

final class AccountDeletionStatusTests: XCTestCase {
    func testNoActionsWithoutKnownServiceAccountState() {
        for state: AccountDeletionStatus in [.unavailable, .signedOut, .completed] {
            XCTAssertFalse(state.canRequest)
            XCTAssertFalse(state.canCancel(at: .now))
        }
        XCTAssertTrue(AccountDeletionStatus.eligible.canRequest)
        XCTAssertTrue(AccountDeletionStatus.cancelled.canRequest)
    }

    func testPendingUsesServerDeadlineAndDoesNotInventCompletion() {
        let deadline = Date(timeIntervalSince1970: 1_800_000_000)
        let status = AccountDeletionStatus.pending(cancelBy: deadline)
        XCTAssertFalse(status.canRequest)
        XCTAssertTrue(status.canCancel(at: deadline.addingTimeInterval(-1)))
        XCTAssertFalse(status.canCancel(at: deadline))
        XCTAssertFalse(status.canCancel(at: deadline.addingTimeInterval(1)))
        XCTAssertNotEqual(status, .completed)
    }
}
