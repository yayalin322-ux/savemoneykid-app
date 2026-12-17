import XCTest
@testable import PrivacyCore

final class AppearanceTests: XCTestCase {
    func testPersistedChoicesAndUnknownFallback() {
        XCTAssertEqual(AppearanceMode.allCases.map(\.rawValue), ["system", "light", "dark"])
        for mode in AppearanceMode.allCases { XCTAssertEqual(AppearanceMode.resolve(mode.rawValue), mode) }
        XCTAssertEqual(AppearanceMode.resolve(""), .system)
        XCTAssertEqual(AppearanceMode.resolve("unsupported"), .system)
    }
}
