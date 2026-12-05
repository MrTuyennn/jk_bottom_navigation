import XCTest

/// Drives the lens tab bar like a finger (long press + drag + hold) so screenshots of the held
/// lens can be captured from outside with `xcrun simctl io booted screenshot`.
/// Each phase holds still for a few seconds; see tool/ios_screenshots.sh.
final class LensScreenshotUITests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  func testCaptureLensStates() {
    let app = XCUIApplication()
    app.launch()
    let window = app.windows.firstMatch
    XCTAssertTrue(window.waitForExistence(timeout: 20))

    // Tab bar centre line and tab centres, as fractions of the window (iPhone 17 Pro layout).
    func point(_ x: CGFloat) -> XCUICoordinate {
      window.coordinate(withNormalizedOffset: CGVector(dx: x / 402, dy: 793 / 874))
    }
    let chats: CGFloat = 53, calls: CGFloat = 127, contacts: CGFloat = 201, settings: CGFloat = 276

    // Phase 1 (≈4 s): resting state.
    sleep(4)

    // Phase 2 (≈4 s): held lens parked between Calls and Contacts.
    point(chats).press(
      forDuration: 0.6, thenDragTo: point((calls + contacts) / 2),
      withVelocity: XCUIGestureVelocity(300), thenHoldForDuration: 4)
    sleep(2)

    // Phase 3 (≈4 s): fast drag to Settings and hold there.
    point(contacts).press(
      forDuration: 0.6, thenDragTo: point(settings),
      withVelocity: .fast, thenHoldForDuration: 4)
    sleep(4)
  }
}
