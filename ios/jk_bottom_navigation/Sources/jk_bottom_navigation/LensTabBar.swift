import SwiftUI
import UIKit

@MainActor
private enum Haptics {
  static let selection = UISelectionFeedbackGenerator()
  static let impact = UIImpactFeedbackGenerator(style: .light)
}

/// Floating capsule tab bar with a draggable "lens", plus optional round search button.
struct LensTabBar: View {
  @ObservedObject var model: TabBarModel
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Namespace private var glassNamespace

  var body: some View {
    GeometryReader { geo in
      let barHeight = max(geo.size.height - LensPhysics.liftHeadroom, 1)
      bar(height: barHeight)
        .frame(width: geo.size.width, height: barHeight)
        .offset(y: LensPhysics.liftHeadroom)
    }
    .ignoresSafeArea()
  }

  private var layoutAnimation: Animation {
    reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.38, dampingFraction: 0.8)
  }

  @ViewBuilder
  private func bar(height: CGFloat) -> some View {
    if #available(iOS 26.0, *) {
      GlassEffectContainer(spacing: 12) {
        HStack(spacing: 10) {
          TabsCapsule(model: model, reduceMotion: reduceMotion)
            .glassEffect(.regular, in: .capsule)
            .glassEffectID("bar", in: glassNamespace)
          if model.showSearch {
            SearchButton(action: model.onSearchTap)
              .frame(width: height, height: height)
              .glassEffect(.regular.interactive(), in: .circle)
              .glassEffectID("search", in: glassNamespace)
          }
        }
      }
      .animation(layoutAnimation, value: model.showSearch)
    } else {
      HStack(spacing: 10) {
        TabsCapsule(model: model, reduceMotion: reduceMotion)
          .background(.ultraThinMaterial, in: Capsule())
          .overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
          .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
        if model.showSearch {
          SearchButton(action: model.onSearchTap)
            .frame(width: height, height: height)
            .background(.ultraThinMaterial, in: Circle())
            .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
            .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
            .transition(.scale.combined(with: .opacity))
        }
      }
      .animation(layoutAnimation, value: model.showSearch)
    }
  }
}

private struct SearchButton: View {
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Image(systemName: "magnifyingglass")
        .font(.system(size: 20, weight: .semibold))
        .foregroundStyle(Color.primary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text("Search"))
  }
}

private struct TabsCapsule: View {
  /// Space at both ends of the bar, so the wide lens stays inside it.
  static let endPadding: CGFloat = 12

  @ObservedObject var model: TabBarModel
  let reduceMotion: Bool

  /// Lens centre while held/dragged. `nil` = centre of the selected tab.
  @State private var lensX: CGFloat?
  @State private var holding = false
  @State private var stretch: CGFloat = 0
  @State private var previewIndex: Int?
  @State private var velocity: CGFloat = 0
  @State private var lastSample: (x: CGFloat, time: Date)?
  @State private var didDrag = false
  @State private var sentDuringDrag: Int?
  @State private var suppressTapUntil = Date.distantPast
  @State private var stretchDecay: DispatchWorkItem?

  private static let space = "jk_tabs"
  private static let lensInset: CGFloat = 4
  private static let lensSideInset: CGFloat = -8

  private var accent: Color { model.accent ?? .blue }

  private var commitAnimation: Animation {
    reduceMotion
      ? .easeOut(duration: 0.15)
      : .spring(response: LensPhysics.springResponse, dampingFraction: LensPhysics.springDamping)
  }

  var body: some View {
    GeometryReader { geo in
      let count = max(model.items.count, 1)
      let tabWidth = geo.size.width / CGFloat(count)
      let height = geo.size.height
      let x = lensX ?? LensPhysics.center(of: model.selected, tabWidth: tabWidth)
      let hold: CGFloat = holding ? 1 : 0
      let lift = LensPhysics.lensLift(holdProgress: hold, reduceMotion: reduceMotion)
      let lensW = tabWidth - Self.lensSideInset * 2
      let lensH = height - Self.lensInset * 2
      let sx = LensPhysics.lensScaleX(stretch: stretch, holding: holding, reduceMotion: reduceMotion)
      let sy = LensPhysics.lensScaleY(stretch: stretch, holding: holding, reduceMotion: reduceMotion)

      ZStack(alignment: .topLeading) {
        // Glass body.
        lens
          .frame(width: lensW, height: lensH)
          .scaleEffect(x: sx, y: sy)
          .position(x: x, y: height / 2 - lift)
          .accessibilityHidden(true)

        // iOS 26: clear Liquid Glass lens *behind* the icons (glass frosts whatever it covers,
        // so icons stay on top and sharp). Own container so it doesn't merge with the bar glass.
        if #available(iOS 26.0, *), holding {
          GlassEffectContainer {
            Capsule()
              .fill(model.lensColor?.opacity(0.4) ?? accent.opacity(0.06))
              .glassEffect(.clear.interactive(), in: .capsule)
          }
          .frame(width: lensW, height: lensH)
          .scaleEffect(x: sx, y: sy)
          .position(x: x, y: height / 2 - lift)
          .allowsHitTesting(false)
          .accessibilityHidden(true)
          .transition(.opacity)
        }

        // Chromatic dispersion at the rim: orange / cyan copies of the icons, shifted apart,
        // visible only in a thin band along the lens edge.
        if holding && !reduceMotion {
          let ring = Capsule()
            .strokeBorder(Color.black, lineWidth: LensPhysics.glassRimBand)
            .frame(width: lensW, height: lensH)
            .scaleEffect(x: sx, y: sy)
            .position(x: x, y: height / 2 - lift)
          let shift = LensPhysics.dispersionShift(stretch: stretch)
          tabsRow(tabWidth: tabWidth, height: height, x: x, color: Color(red: 1.0, green: 0.55, blue: 0.2), badges: false)
            .offset(x: -shift)
            .mask(ring)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
          tabsRow(tabWidth: tabWidth, height: height, x: x, color: Color(red: 0.25, green: 0.8, blue: 1.0), badges: false)
            .offset(x: shift)
            .mask(ring)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
        }

        // Icons: base colour everywhere, accent colour only inside the lens, badges on top.
        ZStack(alignment: .topLeading) {
          tabsRow(tabWidth: tabWidth, height: height, x: x, color: Color.primary.opacity(0.78), badges: false)
            // Hidden inside the lens, so it can't fringe the active icon.
            .mask(
              ZStack {
                Rectangle().padding(-Self.endPadding)
                Capsule()
                  .frame(width: lensW, height: lensH)
                  .scaleEffect(x: sx, y: sy)
                  .position(x: x, y: height / 2 - lift)
                  .blendMode(.destinationOut)
              }
              .compositingGroup()
            )
            .accessibilityElement(children: .contain)
          tabsRow(tabWidth: tabWidth, height: height, x: x, color: accent, badges: false, active: true)
            .mask(
              Capsule()
                .frame(width: lensW, height: lensH)
                .scaleEffect(x: sx, y: sy)
                .position(x: x, y: height / 2 - lift)
            )
            .accessibilityHidden(true)
            .allowsHitTesting(false)
          tabsRow(tabWidth: tabWidth, height: height, x: x, color: .clear, badges: true)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
        }

        // Rim highlight with a prism-like orange / cyan glint.
        RimHighlight(strength: LensPhysics.rimStrength(holdProgress: hold))
          .frame(width: lensW, height: lensH)
          .scaleEffect(x: sx, y: sy)
          .position(x: x, y: height / 2 - lift)
          .allowsHitTesting(false)
          .accessibilityHidden(true)
      }
      .coordinateSpace(name: Self.space)
      .contentShape(Capsule().inset(by: -Self.endPadding))
      .gesture(holdGesture(tabWidth: tabWidth, count: count))
      .modifier(SpatialTap(space: Self.space) { px in
        tap(index: LensPhysics.index(at: px, tabWidth: tabWidth, count: count))
      })
    }
    .padding(.horizontal, Self.endPadding)
    .accessibilityElement(children: .contain)
  }

  /// One row of tab glyphs. Only the base row (`badges == false`, not masked) carries accessibility.
  private func tabsRow(
    tabWidth: CGFloat, height: CGFloat, x: CGFloat, color: Color, badges: Bool, active: Bool = false
  ) -> some View {
    HStack(spacing: 0) {
      ForEach(model.items) { item in
        let dist = x - LensPhysics.center(of: item.id, tabWidth: tabWidth)
        TabCell(
          item: item,
          color: color,
          showBadge: badges,
          active: active,
          textStyle: model.textStyle,
          iconScale: LensPhysics.iconScale(
            distance: dist, tabWidth: tabWidth, holding: holding, reduceMotion: reduceMotion)
        )
        .frame(width: tabWidth, height: height)
        .contentShape(Rectangle())
        .modifier(LegacyTap { tap(index: item.id) })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(item.title))
        .accessibilityValue(Text(badgeDescription(item.badge)))
        .accessibilityAddTraits(item.id == model.selected ? [.isButton, .isSelected] : [.isButton])
        .accessibilityAction { tap(index: item.id) }
      }
    }
  }

  @ViewBuilder
  private var lens: some View {
    if #available(iOS 26.0, *), holding {
      Color.clear  // the glass lens above draws the body
    } else {
      Capsule().fill(model.lensColor ?? accent.opacity(holding ? 0.18 : 0.15))
    }
  }

  private func badgeDescription(_ badge: Int?) -> String {
    guard let b = badge, b > 0 else { return "" }
    return "\(b)"
  }

  // MARK: - Gestures

  private func holdGesture(tabWidth: CGFloat, count: Int) -> some Gesture {
    LongPressGesture(minimumDuration: LensPhysics.longPressDuration, maximumDistance: LensPhysics.tapSlop)
      .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space)))
      .onChanged { value in
        switch value {
        case .second(true, nil):
          beginHold()
        case .second(true, let drag?):
          beginHold()
          dragChanged(drag, tabWidth: tabWidth, count: count)
        default:
          break
        }
      }
      .onEnded { value in
        guard case .second(true, _) = value else { return }
        endHold(tabWidth: tabWidth, count: count)
      }
  }

  private func beginHold() {
    guard !holding else { return }
    Haptics.impact.impactOccurred()
    Haptics.selection.prepare()
    didDrag = false
    sentDuringDrag = nil
    lastSample = nil
    velocity = 0
    withAnimation(reduceMotion ? .easeOut(duration: 0.12) : .spring(response: 0.3, dampingFraction: 0.7)) {
      holding = true
    }
  }

  private func dragChanged(_ drag: DragGesture.Value, tabWidth: CGFloat, count: Int) {
    let x = LensPhysics.clampLens(x: drag.location.x, tabWidth: tabWidth, count: count)

    if let last = lastSample {
      let dt = drag.time.timeIntervalSince(last.time)
      if dt > 0.001 {
        let instant = (drag.location.x - last.x) / CGFloat(dt)
        velocity = velocity * 0.4 + instant * 0.6
      }
    }
    lastSample = (drag.location.x, drag.time)

    if !didDrag {
      didDrag = true
      withAnimation(reduceMotion ? .easeOut(duration: 0.12) : .spring(response: 0.25, dampingFraction: 0.8)) {
        lensX = x
      }
    } else {
      withAnimation(.interactiveSpring(response: 0.15, dampingFraction: 0.86)) {
        lensX = x
        stretch = LensPhysics.stretch(velocityX: velocity, reduceMotion: reduceMotion)
      }
    }
    scheduleStretchDecay()

    let idx = LensPhysics.index(at: x, tabWidth: tabWidth, count: count)
    if idx != (previewIndex ?? model.selected) {
      Haptics.selection.selectionChanged()
      previewIndex = idx
      model.onPreview(idx)
      if model.changePageWhileDragging {
        model.selected = idx
        sentDuringDrag = idx
        model.onTap(idx)
      }
    }
  }

  /// Relaxes the stretch when the finger stops moving.
  private func scheduleStretchDecay() {
    stretchDecay?.cancel()
    let work = DispatchWorkItem {
      velocity = 0
      withAnimation(.easeOut(duration: 0.2)) { stretch = 0 }
    }
    stretchDecay = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.08, execute: work)
  }

  private func endHold(tabWidth: CGFloat, count: Int) {
    stretchDecay?.cancel()
    if didDrag, let x = lensX {
      // Released after dragging: commit the tab under the lens. Block the
      // simultaneous tap recogniser from committing again.
      suppressTapUntil = Date().addingTimeInterval(0.3)
      let idx = LensPhysics.index(at: x, tabWidth: tabWidth, count: count)
      if idx != model.selected { Haptics.selection.selectionChanged() }
      withAnimation(commitAnimation) {
        model.selected = idx
        lensX = nil
        holding = false
        stretch = 0
        previewIndex = nil
      }
      if sentDuringDrag != idx { model.onTap(idx) }
    } else {
      // Held without moving: shrink back; the tap recogniser commits the tab.
      withAnimation(commitAnimation) {
        lensX = nil
        holding = false
        stretch = 0
        previewIndex = nil
      }
    }
    didDrag = false
    lastSample = nil
    velocity = 0
  }

  private func tap(index: Int) {
    guard Date() >= suppressTapUntil, model.items.indices.contains(index) else { return }
    if index != model.selected { Haptics.selection.selectionChanged() }
    withAnimation(commitAnimation) {
      model.selected = index
      lensX = nil
      previewIndex = nil
    }
    model.onTap(index)
  }
}

/// iOS 16+: one `SpatialTapGesture` on the whole bar (simultaneous with the hold gesture).
private struct SpatialTap: ViewModifier {
  let space: String
  let action: (CGFloat) -> Void

  func body(content: Content) -> some View {
    if #available(iOS 16.0, *) {
      content.simultaneousGesture(
        SpatialTapGesture(coordinateSpace: .named(space)).onEnded { action($0.location.x) }
      )
    } else {
      content
    }
  }
}

/// iOS 15 fallback: a tap gesture per cell.
private struct LegacyTap: ViewModifier {
  let action: () -> Void

  func body(content: Content) -> some View {
    if #available(iOS 16.0, *) {
      content
    } else {
      content.onTapGesture(perform: action)
    }
  }
}

/// Thin bright rim (top brighter) plus an orange / cyan prism glint on the sides.
private struct RimHighlight: View {
  let strength: CGFloat

  private static let prism = Gradient(stops: [
    .init(color: Color(red: 0.35, green: 0.85, blue: 1.0).opacity(0.9), location: 0.0),
    .init(color: .clear, location: 0.14),
    .init(color: .clear, location: 0.36),
    .init(color: Color(red: 1.0, green: 0.62, blue: 0.25).opacity(0.9), location: 0.5),
    .init(color: .clear, location: 0.64),
    .init(color: .clear, location: 0.86),
    .init(color: Color(red: 0.35, green: 0.85, blue: 1.0).opacity(0.9), location: 1.0),
  ])

  var body: some View {
    ZStack {
      Capsule()
        .strokeBorder(
          LinearGradient(
            colors: [Color.white.opacity(0.85), Color.white.opacity(0.12), Color.white.opacity(0.45)],
            startPoint: .top, endPoint: .bottom),
          lineWidth: 1)
      Capsule()
        .strokeBorder(AngularGradient(gradient: Self.prism, center: .center), lineWidth: 1.5)
        .blur(radius: 0.6)
    }
    .opacity(Double(strength))
  }
}

private struct TabCell: View {
  /// Label margin from each side of the tab cell; small so 5 tabs keep one font size.
  private static let labelInset: CGFloat = 2

  let item: TabItem
  let color: Color
  let showBadge: Bool
  /// Inside the lens: draws the item's active icon when it has one.
  var active: Bool = false
  let textStyle: TabTextStyle
  let iconScale: CGFloat

  var body: some View {
    VStack(spacing: 2) {
      icon
        .frame(height: 26)
        .foregroundStyle(showBadge ? Color.clear : color)
        .overlay(alignment: .topTrailing) { if showBadge { badge } }
        .scaleEffect(iconScale)
      Text(item.title)
        .font(textStyle.font)
        .tracking(textStyle.letterSpacing ?? 0)
        .lineLimit(1)
        .truncationMode(.tail)
        .minimumScaleFactor(0.8)
        .foregroundStyle(showBadge ? Color.clear : color)
        // Keep the label inside the resting lens: long titles shrink, then truncate.
        .padding(.horizontal, Self.labelInset)
    }
  }

  @ViewBuilder
  private var icon: some View {
    if let image = (active ? item.selectedIconImage : nil) ?? item.iconImage {
      Image(uiImage: image)
        .renderingMode(.template)
        .resizable()
        .scaledToFit()
        .frame(width: tabIconSize, height: tabIconSize)
    } else {
      Image(systemName: item.symbol)
        .font(.system(size: 20, weight: .semibold))
    }
  }

  @ViewBuilder
  private var badge: some View {
    if let b = item.badge, b > 0 {
      Text(b > 99 ? "99+" : "\(b)")
        .font(.system(size: 11, weight: .bold))
        .foregroundStyle(Color.white)
        .padding(.horizontal, 5)
        .frame(minWidth: 17, minHeight: 17)
        .background(Capsule().fill(Color.red))
        .offset(x: 12, y: -6)
        .fixedSize()
    }
  }
}
