import XCTest
@testable import SettingsCore

final class SettingsAreaTests: XCTestCase {
    func testNavigationGroupsExposeEveryCategoryExactlyOnce() {
        let areas = SettingsArea.personal + SettingsArea.everyday + SettingsArea.resources
        XCTAssertEqual(Set(areas), Set(SettingsArea.allCases))
        XCTAssertEqual(areas.count, Set(areas).count)
        XCTAssertEqual(Set(areas.map(\.title)).count, areas.count)
        XCTAssertEqual(areas.prefix(3), [.account, .appearance, .privacy])
        XCTAssertTrue(areas.contains(.ledger) && areas.contains(.data))
    }
}
