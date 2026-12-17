@testable import ContextTranslateDiscovery
import Carbon
import XCTest

final class SelectionGeometryTests: XCTestCase {
    private let primary = CGRect(x: 0, y: 0, width: 1440, height: 900)

    func testConvertsTopLeftRectOnPrimaryScreen() {
        // Selection 100 pt from the top, 20 pt high.
        let rect = CGRect(x: 200, y: 100, width: 80, height: 20)
        let anchor = SelectionGeometryReader.cocoaAnchor(fromAccessibilityRect: rect, primaryScreenFrame: primary)

        XCTAssertEqual(anchor.x, 280)
        XCTAssertEqual(anchor.y, 780)
        XCTAssertTrue(primary.contains(anchor))
    }

    func testConvertsRectOnSecondScreenAboveAndLeftOfPrimary() {
        // Cocoa frame of a second screen above and to the left of the primary screen.
        let secondary = CGRect(x: -1920, y: 900, width: 1920, height: 1080)
        // In accessibility coordinates this screen spans y -1080...0.
        let rect = CGRect(x: -1000, y: -500, width: 100, height: 20)
        let anchor = SelectionGeometryReader.cocoaAnchor(fromAccessibilityRect: rect, primaryScreenFrame: primary)

        XCTAssertEqual(anchor.x, -900)
        XCTAssertEqual(anchor.y, 1380)
        XCTAssertTrue(secondary.contains(anchor))
        XCTAssertFalse(primary.contains(anchor))
    }
}

final class ShortcutValidationTests: XCTestCase {
    func testRejectsNoModifier() {
        XCTAssertFalse(GlobalShortcut.hasRequiredModifier(0))
    }

    func testRejectsShiftAlone() {
        XCTAssertFalse(GlobalShortcut.hasRequiredModifier(UInt32(shiftKey)))
    }

    func testAcceptsCommandControlOrOption() {
        XCTAssertTrue(GlobalShortcut.hasRequiredModifier(UInt32(cmdKey)))
        XCTAssertTrue(GlobalShortcut.hasRequiredModifier(UInt32(controlKey)))
        XCTAssertTrue(GlobalShortcut.hasRequiredModifier(UInt32(optionKey)))
        XCTAssertTrue(GlobalShortcut.hasRequiredModifier(UInt32(shiftKey | optionKey)))
    }

    func testDefaultShortcutIsValid() {
        XCTAssertTrue(GlobalShortcut.hasRequiredModifier(GlobalShortcut.defaultShortcut.modifiers))
    }
}

final class ClipboardRestoreTests: XCTestCase {
    func testLeavesClipboardWhenCopyDidNotHappen() {
        XCTAssertEqual(
            TextCaptureService.clipboardRestoreAction(changeCountBeforeCopy: 5, changeCountAfterCopy: 5, currentChangeCount: 5),
            .leaveUntouched
        )
    }

    func testRestoresWhenOnlyOurCopyChangedClipboard() {
        XCTAssertEqual(
            TextCaptureService.clipboardRestoreAction(changeCountBeforeCopy: 5, changeCountAfterCopy: 6, currentChangeCount: 6),
            .restorePrevious
        )
    }

    func testKeepsNewerContentWrittenAfterOurCopy() {
        XCTAssertEqual(
            TextCaptureService.clipboardRestoreAction(changeCountBeforeCopy: 5, changeCountAfterCopy: 6, currentChangeCount: 7),
            .keepNewerContent
        )
    }
}
