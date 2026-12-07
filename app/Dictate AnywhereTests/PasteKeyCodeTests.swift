import XCTest
@testable import Dictate_Anywhere

final class PasteKeyCodeTests: XCTestCase {
    func testPasteKeyFollowsTheLayoutsCommandCharacter() {
        // ANSI layouts, and Dvorak - QWERTY Command: the ANSI V key types "v".
        XCTAssertEqual(TextInserter.pasteKeyCode { $0 == 9 ? "v" : "x" }, 9)
        // Dvorak: "v" is on the ANSI "." key (47); the ANSI V key types "k".
        XCTAssertEqual(TextInserter.pasteKeyCode { [9: "k", 47: "v"][$0] }, 47)
        XCTAssertEqual(TextInserter.pasteKeyCode { $0 == 47 ? "V" : nil }, 47)
        // Non-Latin layouts have no "v"; Command shortcuts use the ANSI V key.
        XCTAssertEqual(TextInserter.pasteKeyCode { $0 == 9 ? "м" : "ж" }, 9)
        XCTAssertEqual(TextInserter.pasteKeyCode { _ in nil }, 9)
    }
}
