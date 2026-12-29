import Flutter
import UIKit

/// Nimmt nur Berührungen an, die in der eigenen Ansicht begonnen haben. UIKit reicht unbehandelte
/// Berührungen eines präsentierten View-Controllers (Kamera, Scanner) an den präsentierenden weiter;
/// Flutter hielte sie für Tipps auf die App darunter und schlösse etwa das offene Sheet (#1355).
final class GainerFlutterViewController: FlutterViewController {
  private var ownTouches = OwnTouches()

  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
    let own = ownTouches.began(touches, in: view)
    if !own.isEmpty { super.touchesBegan(own, with: event) }
  }

  override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
    let own = ownTouches.moved(touches)
    if !own.isEmpty { super.touchesMoved(own, with: event) }
  }

  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
    let own = ownTouches.ended(touches)
    if !own.isEmpty { super.touchesEnded(own, with: event) }
  }

  override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
    let own = ownTouches.ended(touches)
    if !own.isEmpty { super.touchesCancelled(own, with: event) }
  }
}

/// Merkt sich vom Beginn bis zum Ende, welche Berührungen zur App gehören. So sieht Flutter jede
/// Berührung ganz oder gar nicht, auch wenn ihre Ansicht unterwegs verschwindet.
@MainActor
struct OwnTouches {
  private var active: Set<ObjectIdentifier> = []

  mutating func began(_ touches: Set<UITouch>, in view: UIView) -> Set<UITouch> {
    // UIKit verwendet UITouch-Objekte wieder; ein alter Eintrag zählt nicht mehr.
    active.subtract(touches.map { ObjectIdentifier($0) })
    let own = touches.filter { $0.view?.isDescendant(of: view) ?? false }
    active.formUnion(own.map { ObjectIdentifier($0) })
    return own
  }

  func moved(_ touches: Set<UITouch>) -> Set<UITouch> {
    touches.filter { active.contains(ObjectIdentifier($0)) }
  }

  mutating func ended(_ touches: Set<UITouch>) -> Set<UITouch> {
    let own = moved(touches)
    active.subtract(own.map { ObjectIdentifier($0) })
    return own
  }
}
