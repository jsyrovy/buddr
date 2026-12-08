import AppKit
import SwiftUI

/// Owns the buddy panel: creates it with the SwiftUI content and places it on screen, where the user left it last
/// time on one of the connected displays (`PanelPositions`). Also owns the name plate under the buddy, a child window
/// of the buddy panel; room for it is always kept below the panel.
@MainActor
final class BuddyPanelController {
    static let defaultScale = 6
    /// Distance of the panel from the screen edges in its default position.
    private static let margin: CGFloat = 24
    /// How long the displays have to stay unchanged before `onScreensChanged` is called: the notification comes
    /// several times after connecting a display or waking up, and a display may be gone for a moment.
    private static let screenChangeDelay: Duration = .seconds(1)

    /// Points per sprite pixel.
    let scale: Int
    /// Called when the buddy is clicked rather than dragged.
    var onClick: (() -> Void)?
    /// Called once the displays have changed and settled, with the buddy's place on them (`placedOrigin()`).
    var onScreensChanged: ((NSPoint) -> Void)?
    private let panel: BuddyPanel
    private let plate: NamePlatePanel
    /// The agent the name plate names, and which of its parts are shown.
    private var namePlate: NamePlate?
    private var namePlateFields = NamePlate.Field.all
    /// What the name plate shows; `nil` without a plate.
    private var label: NamePlate.Label?
    /// Whether the plate is hidden although it has a text, while the buddy runs away and back.
    private var isPlateSuppressed = false
    /// Fades the buddy and its plate while the pointer is over it.
    private let hover = BuddyHover()
    /// Whether the buddy can be dragged and clicked at all (`setInteractive(_:)`).
    private var isInteractive = true
    /// Whether clicks go through the faded buddy to whatever is below.
    private var letsClicksThrough = false
    private var screenObserver: NSObjectProtocol?
    private let screensSettled = Countdown()
    /// Whether the mouse button pressed on the buddy is held; the buddy is not moved away under the pointer then.
    private var isDragging = false
    private let positionStore: PanelPositionStore
    /// Where the user left the buddy on every display; loaded in `show()`.
    private var positions = PanelPositions()

    init(
        animation: BuddyAnimationDriver, scale: Int = defaultScale, positionStore: PanelPositionStore = .init()
    ) {
        self.scale = scale
        self.positionStore = positionStore
        // The size is set explicitly: `NSHostingView.fittingSize` is still zero here, and placing a zero-sized panel
        // in the corner pushed the real panel off screen.
        panel = BuddyPanel(contentRect: NSRect(origin: .zero, size: BuddyView.size(scale: scale)))
        let hostingView = NSHostingView(rootView: BuddyView(animation: animation, scale: scale))
        // The content has a fixed size; don't let SwiftUI updates re-evaluate the window size on every frame.
        hostingView.sizingOptions = []
        panel.contentView = hostingView
        panel.trackPointer(in: hostingView)
        plate = NamePlatePanel(scale: NamePlateLayout.plateScale(buddyScale: scale))
        panel.onDragEnd = { [weak self] wasClick in
            self?.dragEnded(wasClick: wasClick)
        }
        panel.onClick = { [weak self] in
            self?.onClick?()
        }
        panel.onMouseDown = { [weak self, hover] in
            self?.isDragging = true
            hover.touched()
        }
        panel.onPointerEntered = { [hover] in
            hover.pointerEntered()
        }
        hover.area = { [weak self] in
            self?.hoverArea ?? .zero
        }
        hover.onChange = { [weak self] opacity, letsClicksThrough in
            self?.setOpacity(opacity, letsClicksThrough: letsClicksThrough)
        }
    }

    func show() {
        positions = positionStore.load(panelSize: panel.frame.size, screens: PanelPositionStore.screens)
        if let origin = placedOrigin() {
            panel.setFrameOrigin(origin)
        }
        panel.orderFrontRegardless()
        updatePlate()
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.screensChanged()
            }
        }
    }

    private func screensChanged() {
        layoutPlate()
        screensSettled.start(after: Self.screenChangeDelay) { [weak self] in
            self?.placeOnScreens()
        }
    }

    /// Reports the buddy's place on the settled displays (`onScreensChanged`); while the buddy is held, only once it is
    /// released, so it doesn't jump away under the pointer.
    private func placeOnScreens() {
        guard !isDragging else {
            screensChanged()
            return
        }
        guard let origin = placedOrigin() else { return }
        onScreensChanged?(origin)
        // The buddy may have jumped under the pointer, which reports nothing then.
        hover.pointerEntered()
    }

    /// Hides the panel (for example while a fullscreen window covers its display) or shows it again in place.
    func setHidden(_ hidden: Bool) {
        if hidden {
            panel.orderOut(nil)
        } else {
            panel.orderFrontRegardless()
        }
        updatePlate()
    }

    var frame: NSRect {
        panel.frame
    }

    func setOrigin(_ origin: NSPoint) {
        panel.setFrameOrigin(origin)
        layoutPlate()
    }

    /// Names `namePlate` on the plate under the buddy, or shows no plate for `nil`.
    func setNamePlate(_ namePlate: NamePlate?) {
        self.namePlate = namePlate
        updateLabel()
    }

    /// The parts of the name the plate shows; none turns it off.
    func setNamePlateFields(_ fields: Set<NamePlate.Field>) {
        namePlateFields = fields
        updateLabel()
    }

    /// Draws the plate only when its text changes.
    private func updateLabel() {
        let label = namePlate?.label(showing: namePlateFields)
        guard label != self.label else { return }
        self.label = label
        if let label {
            plate.show(label)
        }
        updatePlate()
    }

    /// Hides the plate while the buddy runs away and back; it shows again (if there is one) when lifted.
    func setNamePlateSuppressed(_ suppressed: Bool) {
        isPlateSuppressed = suppressed
        updatePlate()
    }

    private var showsPlate: Bool {
        label != nil && !isPlateSuppressed && panel.isVisible
    }

    /// Shows the plate as a child of the buddy panel while it should be seen, otherwise takes it away. Done explicitly
    /// rather than relying on how AppKit orders child windows with their parent.
    private func updatePlate() {
        if showsPlate {
            layoutPlate()
            if plate.parent == nil {
                panel.addChildWindow(plate, ordered: .above)
            }
            plate.orderFrontRegardless()
        } else {
            if plate.parent != nil {
                panel.removeChildWindow(plate)
            }
            plate.orderOut(nil)
        }
    }

    /// Places a visible plate under the buddy, inside the visible area of the buddy's screen. A child window moves
    /// with its parent on its own, but keeping it on screen depends on where the buddy is.
    private func layoutPlate() {
        guard showsPlate, let screen = screen(for: panel.frame) else { return }
        let frame = NamePlateLayout.frame(
            plateSize: plate.frame.size, buddyFrame: panel.frame, visibleFrame: screen.visibleFrame,
            plateScale: plate.scale)
        if frame.origin != plate.frame.origin {
            plate.setFrameOrigin(frame.origin)
        }
    }

    /// Whether the buddy can be dragged and clicked; off while it escapes, so it can't be grabbed on the run. Off also
    /// stops fading it under the pointer.
    func setInteractive(_ interactive: Bool) {
        isInteractive = interactive
        hover.setEnabled(interactive)
        updateIgnoresMouseEvents()
    }

    /// What the buddy does while the pointer is over it.
    func setHoverMode(_ mode: HoverMode) {
        hover.setMode(mode)
    }

    /// Where the pointer counts as over the buddy: the panel and the plate under it, so the text below the plate can be
    /// read too.
    private var hoverArea: NSRect {
        showsPlate ? panel.frame.union(plate.frame) : panel.frame
    }

    private func setOpacity(_ opacity: Double, letsClicksThrough: Bool) {
        panel.alphaValue = opacity
        plate.alphaValue = opacity
        self.letsClicksThrough = letsClicksThrough
        updateIgnoresMouseEvents()
    }

    /// Set only when it changes, not on every frame of a fade.
    private func updateIgnoresMouseEvents() {
        let ignores = !isInteractive || letsClicksThrough
        if panel.ignoresMouseEvents != ignores {
            panel.ignoresMouseEvents = ignores
        }
    }

    /// The screen for a panel at `frame`: the one showing most of it, or the nearest one.
    func screen(for frame: NSRect) -> NSScreen? {
        let screens = NSScreen.screens
        return ScreenGeometry.screen(for: frame, in: screens.map(\.frame)).map { screens[$0] }
    }

    /// Where a panel at `frame` may sit: moved into the visible area of its screen (outside the menu bar and the
    /// Dock), with room for the name plate below it. `nil` without screens.
    func onScreenOrigin(for frame: NSRect) -> NSPoint? {
        screen(for: frame).map {
            Self.onScreenOrigin(of: frame, in: $0.visibleFrame, reservedBelow: reservedBelow)
        }
    }

    /// Room for the name plate below the panel.
    private var reservedBelow: CGFloat {
        NamePlateLayout.reservedHeight(buddyScale: scale)
    }

    /// Origin that moves a panel at `frame` into `visibleFrame`, together with `reservedBelow` points below it.
    static func onScreenOrigin(of frame: NSRect, in visibleFrame: NSRect, reservedBelow: CGFloat) -> NSPoint {
        let extended = NSRect(
            x: frame.minX, y: frame.minY - reservedBelow, width: frame.width, height: frame.height + reservedBelow)
        let origin = ScreenGeometry.clampedOrigin(of: extended, into: visibleFrame)
        return NSPoint(x: origin.x, y: origin.y + reservedBelow)
    }

    /// Moves the panel back on screen after a drag, so it can't be dragged out of sight by accident, and remembers
    /// the position on its display, which becomes the preferred one. A click (petting) is no drag and saves nothing.
    private func dragEnded(wasClick: Bool) {
        isDragging = false
        if let origin = onScreenOrigin(for: panel.frame) {
            setOrigin(origin)
        }
        guard !wasClick, let screen = screen(for: panel.frame), let display = PanelPositionStore.display(of: screen)
        else {
            return
        }
        positions = positions.recording(ScreenAnchor(frame: panel.frame, in: screen.visibleFrame), on: display)
        positionStore.save(positions)
    }

    /// Where the buddy belongs on the connected screens (`PanelPositions.placement(on:)`), with room for the name
    /// plate; without any saved position, the default corner of the primary screen. `nil` without screens.
    private func placedOrigin() -> NSPoint? {
        let screens = PanelPositionStore.screens
        guard let primary = screens.first else { return nil }
        let size = panel.frame.size
        let (visibleFrame, origin): (NSRect, NSPoint)
        if let placement = positions.placement(on: screens.map(\.display)) {
            visibleFrame = screens[placement.screen].visibleFrame
            origin = placement.anchor.origin(size: size, in: visibleFrame)
        } else {
            visibleFrame = primary.visibleFrame
            origin = Self.defaultOrigin(panelSize: size, visibleFrame: visibleFrame, reservedBelow: reservedBelow)
        }
        return Self.onScreenOrigin(
            of: NSRect(origin: origin, size: size), in: visibleFrame, reservedBelow: reservedBelow)
    }

    /// Bottom-right corner of the visible screen area (above the Dock), `margin` away from the edges, with
    /// `reservedBelow` points for the name plate between the panel and the bottom margin.
    static func defaultOrigin(panelSize: CGSize, visibleFrame: NSRect, reservedBelow: CGFloat) -> NSPoint {
        NSPoint(x: visibleFrame.maxX - panelSize.width - margin, y: visibleFrame.minY + margin + reservedBelow)
    }
}
