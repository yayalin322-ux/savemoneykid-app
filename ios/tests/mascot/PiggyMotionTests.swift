import Foundation
import XCTest
@testable import MascotCore

final class PiggyMotionTests: XCTestCase {
    func testNoLoadingDelayOrEmptyScreenWhileReadPendingOrFailed() {
        for hasEntries in [false, true] {
            XCTAssertEqual(LedgerReadState.loading.presentation(hasEntries: hasEntries), .loading)
            XCTAssertFalse(LedgerReadState.loading.allowsWrites)
            XCTAssertEqual(LedgerReadState.unreadable.presentation(hasEntries: hasEntries), .unreadable)
            XCTAssertFalse(LedgerReadState.unreadable.allowsWrites)
        }
        XCTAssertEqual(LedgerReadState.ready.presentation(hasEntries: false), .empty)
        XCTAssertEqual(LedgerReadState.ready.presentation(hasEntries: true), .entries)
        XCTAssertTrue(LedgerReadState.ready.allowsWrites)
    }

    func testReadPreservesKnownDataAndDoesNotTreatCorruptionAsNewLedger() throws {
        struct Snapshot: Codable, Equatable { let expenses: [Int]; let cartQuantities: [String: Int] }
        let existing = Snapshot(expenses: [85], cartQuantities: ["mock": 2])
        let empty = Snapshot(expenses: [], cartQuantities: [:])
        XCTAssertEqual(LedgerSnapshotDecoder.decode(try JSONEncoder().encode(existing), empty: { empty }), existing)
        XCTAssertEqual(LedgerSnapshotDecoder.decode(nil, empty: { empty }), empty)
        XCTAssertNil(LedgerSnapshotDecoder.decode(Data("not-json".utf8), empty: { empty }))
        XCTAssertNil(LedgerSnapshotDecoder.decode("wrong storage type", empty: { empty }))
    }

    func testReducedMotionFreezesAllThreeActions() {
        for pose in [PiggyMotion.success, .seated, .running] {
            XCTAssertEqual(pose.frame(seconds: 0, reduceMotion: true), pose.frame(seconds: 4.75, reduceMotion: true))
            XCTAssertEqual(pose.frame(seconds: 4.75, reduceMotion: true), PiggyMotion.Frame())
        }
    }

    func testSaveCoinAndJumpCompleteExactlyOnce() {
        let success = PiggyMotion.success
        let start = success.frame(seconds: 0, reduceMotion: false)
        let mid = success.frame(seconds: 0.69, reduceMotion: false)
        let end = success.frame(seconds: PiggyMotion.successMotionEnd, reduceMotion: false)
        XCTAssertTrue(start.coinVisible && mid.coinVisible)
        XCTAssertGreaterThan(mid.coinY, start.coinY)
        XCTAssertLessThan(mid.headY, -14)
        XCTAssertFalse(end.coinVisible)
        XCTAssertEqual(end.headY, 0, accuracy: 0.0001)
        XCTAssertEqual(end, success.frame(seconds: 90, reduceMotion: false))
        XCTAssertNotEqual(LedgerSaveMoment.newEntry.title, LedgerSaveMoment.edit.title)
    }

    func testRunningAlternatesStepsWhileSeatedKeepsItsPlace() {
        let t = 1.0 / 10.4
        let run = PiggyMotion.running.frame(seconds: t, reduceMotion: false)
        XCTAssertGreaterThan(run.stride, 10)
        XCTAssertLessThan(PiggyMotion.running.frame(seconds: t * 3, reduceMotion: false).stride, -10)
        let seated = PiggyMotion.seated.frame(seconds: 0.4, reduceMotion: false)
        XCTAssertEqual(seated.headX, 0)
        XCTAssertLessThan(abs(seated.stride), 3)
        XCTAssertNotEqual(seated, PiggyMotion.seated.frame(seconds: 0, reduceMotion: false))
    }
}

final class PiggyPerchTests: XCTestCase {
    func testEntranceLandsThenOnePawLiftsAndReturnsToRest() {
        XCTAssertEqual(PiggyPerchMotion.frame(seconds: 0, animated: true).lift, 18)
        let middle = PiggyPerchMotion.frame(seconds: 0.35, animated: true)
        XCTAssertGreaterThan(middle.lift, 0)
        XCTAssertLessThan(middle.lift, 18)
        XCTAssertEqual(PiggyPerchMotion.frame(seconds: 0.61, animated: true), .init())
        XCTAssertEqual(PiggyPerchMotion.frame(seconds: 0.80, animated: true).pawLift, 9, accuracy: 0.0001)
        XCTAssertEqual(PiggyPerchMotion.frame(seconds: 0.99, animated: true), .init())
    }

    func testReducedMotionNeverMovesAndCompletedMotionDoesNotLoop() {
        for seconds in [0, 0.35, 0.80, 1.12, 600] {
            XCTAssertEqual(PiggyPerchMotion.frame(seconds: seconds, animated: false), .init())
        }
        XCTAssertEqual(PiggyPerchMotion.frame(seconds: PiggyPerchMotion.duration, animated: true), .init())
        XCTAssertEqual(PiggyPerchMotion.frame(seconds: 600, animated: true), .init())
    }
}
