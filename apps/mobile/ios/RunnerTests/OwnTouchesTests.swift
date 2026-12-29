import UIKit
import XCTest
@testable import Runner

/// Berührungen der Kamera, die UIKit an die App darunter weiterreicht (#1355).
@MainActor
final class OwnTouchesTests: XCTestCase {
  private let appView = UIView()

  func testIgnoresTouchOfPresentedViewInEveryPhase() {
    var touches = OwnTouches()
    let foreign: Set<UITouch> = [TouchStub(view: UIView())]

    XCTAssertTrue(touches.began(foreign, in: appView).isEmpty)
    XCTAssertTrue(touches.moved(foreign).isEmpty)
    XCTAssertTrue(touches.ended(foreign).isEmpty)
  }

  func testPassesTouchOfOwnAndEmbeddedView() {
    let embedded = UIView()
    appView.addSubview(embedded)
    for view in [appView, embedded] {
      var touches = OwnTouches()
      let own: Set<UITouch> = [TouchStub(view: view)]

      XCTAssertEqual(touches.began(own, in: appView), own)
      XCTAssertEqual(touches.moved(own), own)
      XCTAssertEqual(touches.ended(own), own)
      XCTAssertTrue(touches.moved(own).isEmpty)
    }
  }

  func testPassesEndOfTouchWhoseViewDisappeared() {
    let embedded = UIView()
    appView.addSubview(embedded)
    var touches = OwnTouches()
    let own: Set<UITouch> = [TouchStub(view: embedded)]
    _ = touches.began(own, in: appView)

    embedded.removeFromSuperview()

    XCTAssertEqual(touches.ended(own), own)
  }

  func testSeparatesMixedTouches() {
    var touches = OwnTouches()
    let own = TouchStub(view: appView)
    let foreign = TouchStub(view: UIView())

    XCTAssertEqual(touches.began([own, foreign], in: appView), [own])
    XCTAssertEqual(touches.ended([own, foreign]), [own])
  }

  func testStoryboardUsesFilteringViewController() {
    let controller = UIStoryboard(name: "Main", bundle: Bundle(for: AppDelegate.self))
      .instantiateInitialViewController()

    XCTAssertTrue(controller is GainerFlutterViewController)
  }
}

private final class TouchStub: UITouch {
  private let stubbedView: UIView

  init(view: UIView) {
    stubbedView = view
    super.init()
  }

  override var view: UIView? { stubbedView }
}
