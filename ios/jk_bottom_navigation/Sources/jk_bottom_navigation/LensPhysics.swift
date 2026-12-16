import CoreGraphics
import Foundation

/// Pure formulas for the lens behaviour. Mirrors `LensPhysics.kt` on Android where the two overlap.
///
/// Sizes were measured on the reference video (3 px = 1 pt, bar 67.3 pt, tabs 69.7 pt apart): the
/// resting lens is 89.3 × 57.3 pt and the held lens 101.7 × 75.3 pt (a little smaller than in the video). Only the lens grows while held;
/// the bar and the round action button keep their size.
public enum LensPhysics {
  /// A touch that lasts this long (seconds) is a "hold" and gets a haptic tick.
  public static let longPressDuration: Double = 0.17
  /// Movement (pt) that still counts as a tap.
  public static let tapSlop: CGFloat = 8
  /// Spring for the release / tap settle: high damping, so no toy-like bounce.
  public static let settleDamping: Double = 0.86
  public static let settleResponse: Double = 0.26
  /// The lens eases to the first touch for this long (seconds); after that it follows 1:1.
  /// How long (s) a lens sent to another tab by a tap stays glass before it lands as the pill.
  public static let travelDuration: Double = 0.24
  public static let barPressScale: CGFloat = 1.04
  /// Underdamped, so the bar overshoots a little on the way up and on the way back.
  public static let barBounceResponse: Double = 0.27
  public static let barBounceDamping: Double = 0.55
  /// Shortest time (s) the bar stays swollen, so that even a very quick tap shows the bounce.
  public static let barMinPressDuration: Double = 0.12
  /// Width (pt) of the band inside the rim that shows the rainbow streaks.
  public static let prismBand: CGFloat = 7.5
  /// Refraction of the Flutter content: width (pt) of the bent band inside the rim, and how far
  /// (pt) outside the lens the band reaches for its pixels. More spread, wider rainbow.
  public static let refractionBand: CGFloat = 11
  public static let refractionSpread: CGFloat = 7
  public static let glideDuration: Double = 0.18

  // MARK: Geometry

  /// Resting pill: a tab + 19 pt wide, 5 pt inside the bar on top and bottom.
  public static let restExtraWidth: CGFloat = 19
  public static let restInset: CGFloat = 5
  /// Held lens: a tab + 44 pt wide, 11.7 pt taller than the bar.
  public static let heldExtraWidth: CGFloat = 32
  public static let heldExtraHeight: CGFloat = 8
  /// Magnification of the bar's content inside the lens, around the lens centre.
  public static let contentMagnification: CGFloat = 1.22
  /// How far (in tabs) the lens may be pulled past the end tabs.
  public static let maxOverscroll: CGFloat = 0.08
  /// Space (pt) the view keeps around the bar for the held lens and the shadow.
  public static let liftHeadroom: CGFloat = 10
  public static let sideRoom: CGFloat = 20
  public static let bottomRoom: CGFloat = 12
  /// Gap (pt) between the bar and the round action button.
  public static let actionGap: CGFloat = 13

  // MARK: Refraction at the rim

  /// Seen through the lens, the content is sampled `slope` pt further out for every pt that the
  /// point lies inside the rim, up to `maxShift` pt. Zero at the rim itself.
  public static let refractionSlope: CGFloat = 0.5
  public static let refractionMaxShift: CGFloat = 3.67
  /// Width (pt) of the two ends of the lens where glyphs are pulled sideways and fringed: the
  /// depth at which the shift above reaches its cap (3.67 / 0.5).
  public static let endBand: CGFloat = 7.3
  /// How much further than the rest of the lens the glyphs are stretched sideways in the end band:
  /// the sample moves 0.5 pt for every pt, so the content is spread over twice the width.
  public static let endStretch: CGFloat = 2
  /// At rest the accent colour stops this far short of the pill's sides, so a neighbouring label
  /// that the pill overlaps by a pt or two isn't coloured in part.
  public static let restContentInset: CGFloat = 6
  /// Offset (pt) of the orange / cyan dispersion copies in the end band.
  public static let dispersionOffset: CGFloat = 2.2

  /// Size of the lens: the resting pill, or the held glass.
  public static func lensSize(tabWidth: CGFloat, barHeight: CGFloat, held: Bool) -> CGSize {
    CGSize(
      width: tabWidth + (held ? heldExtraWidth : restExtraWidth),
      height: max(held ? barHeight + heldExtraHeight : barHeight - restInset * 2, 0))
  }

  /// Magnification of the content under the lens: 1 at rest, 1.17 held (always 1 with Reduce Motion).
  public static func magnification(hold: CGFloat, reduceMotion: Bool = false) -> CGFloat {
    reduceMotion ? 1 : 1 + (contentMagnification - 1) * min(max(hold, 0), 1)
  }

  /// Centre x of tab `index`.
  public static func center(of index: Int, tabWidth: CGFloat) -> CGFloat {
    (CGFloat(index) + 0.5) * tabWidth
  }

  /// Limits the lens centre to the tabs, with a short rubber band past both ends.
  public static func clampLens(x: CGFloat, tabWidth: CGFloat, count: Int) -> CGFloat {
    guard count > 0 else { return 0 }
    let lo = tabWidth / 2
    let hi = tabWidth * CGFloat(count) - tabWidth / 2
    let limit = tabWidth * maxOverscroll
    if x < lo { return lo - min((lo - x) * 0.25, limit) }
    if x > hi { return hi + min((x - hi) * 0.25, limit) }
    return x
  }

  /// Tab index under x.
  public static func index(at x: CGFloat, tabWidth: CGFloat, count: Int) -> Int {
    guard count > 0, tabWidth > 0 else { return 0 }
    return min(max(Int(floor(x / tabWidth)), 0), count - 1)
  }

  /// Whether a gesture that moved `distance` is a tap.
  public static func isTap(movement distance: CGFloat) -> Bool {
    distance < tapSlop
  }

  /// Whether moving the lens from `from` to `to` is a trip to another tab, which it makes as glass.
  public static func isTravel(from: CGFloat, to: CGFloat, tabWidth: CGFloat) -> Bool {
    abs(to - from) > tabWidth / 2
  }

  /// Scale of the bar (not the action button): it swells a little while pressed.
  public static func barScale(pressed: Bool, reduceMotion: Bool = false) -> CGFloat {
    pressed && !reduceMotion ? barPressScale : 1
  }

  /// Rim highlight opacity: 0 at rest → 1 held.
  public static func rimStrength(holdProgress: CGFloat) -> CGFloat {
    min(max(holdProgress, 0), 1)
  }

  // MARK: Bent bar edge

  /// How far outwards (pt) the lens samples at `depth` pt inside its rim.
  public static func refractionShift(depth: CGFloat) -> CGFloat {
    min(max(depth, 0) * refractionSlope, refractionMaxShift)
  }

  /// Signed distance from `point` to the capsule filling `rect` (wider than tall). Negative inside.
  public static func capsuleSDF(_ point: CGPoint, in rect: CGRect) -> CGFloat {
    let r = rect.height / 2
    let dx = abs(point.x - rect.midX) - (rect.width / 2 - r)
    let dy = abs(point.y - rect.midY)
    return hypot(max(dx, 0), dy) - r
  }

  /// Where the outline of `bar` appears when seen through the held `lens`: the points of the lens
  /// whose refracted sample falls on the bar's edge. With the shift above, the edge that lies 4 pt
  /// inside the rim shows about 8 pt inside it, as in the video. One polyline per continuous piece.
  public static func bentOutline(lens: CGRect, bar: CGRect, steps: Int = 40) -> [[CGPoint]] {
    let r = lens.height / 2
    guard r > 0, lens.width >= lens.height, bar.width > 0, bar.height > 0, steps > 0 else { return [] }

    // Rays going out from the lens's spine, in order around its outline.
    var rays: [(x: CGFloat, y: CGFloat, nx: CGFloat, ny: CGFloat)] = []
    let left = lens.minX + r
    let right = lens.maxX - r
    for i in 0..<steps {
      rays.append((left + (right - left) * CGFloat(i) / CGFloat(steps), lens.midY, 0, -1))
    }
    for i in 0..<steps {
      let a = -CGFloat.pi / 2 + .pi * CGFloat(i) / CGFloat(steps)
      rays.append((right, lens.midY, cos(a), sin(a)))
    }
    for i in 0..<steps {
      rays.append((right - (right - left) * CGFloat(i) / CGFloat(steps), lens.midY, 0, 1))
    }
    for i in 0...steps {
      let a = CGFloat.pi / 2 + .pi * CGFloat(i) / CGFloat(steps)
      rays.append((left, lens.midY, cos(a), sin(a)))
    }

    var pieces: [[CGPoint]] = []
    var piece: [CGPoint] = []
    var startsOnEdge = false
    for (i, ray) in rays.enumerated() {
      /// Distance to the bar's edge of what is seen at `depth` inside the rim along the ray.
      func seen(_ depth: CGFloat) -> CGFloat {
        let rho = r - depth + refractionShift(depth: depth)
        return capsuleSDF(CGPoint(x: ray.x + ray.nx * rho, y: ray.y + ray.ny * rho), in: bar)
      }
      guard seen(r) < 0, seen(0) > 0 else {
        if piece.count > 1 { pieces.append(piece) }
        piece = []
        continue
      }
      // `seen` falls from outside the bar at the rim to inside it at the spine.
      var lo: CGFloat = 0
      var hi = r
      for _ in 0..<14 {
        let mid = (lo + hi) / 2
        if seen(mid) > 0 { lo = mid } else { hi = mid }
      }
      if i == 0 { startsOnEdge = true }
      let rho = r - lo
      piece.append(CGPoint(x: ray.x + ray.nx * rho, y: ray.y + ray.ny * rho))
    }
    // The outline is a loop: a piece running over the starting ray is one, not two.
    if startsOnEdge, piece.count > 1, !pieces.isEmpty {
      pieces[0] = piece.dropLast() + pieces[0]
    } else if piece.count > 1 {
      pieces.append(piece)
    }
    return pieces
  }
}
