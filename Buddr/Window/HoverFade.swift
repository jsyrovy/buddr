/// How faded the buddy is while the pointer is over it (`HoverMode`): pure state, updated with the pointer, the ⌥ key,
/// the mouse button and the time.
///
/// The pointer coming over the buddy starts a fade over `fadeDuration`; clicking or dragging the buddy meanwhile (or
/// while it still takes clicks, `touch()`) makes it solid until the pointer leaves, so it can be petted and dragged.
/// Pressing ⌥ with the pointer over it does the same, so it can be dragged without holding ⌥ – a window dragged with
/// ⌥ held shows the system's tiling zones. Once the pointer is gone, the buddy stays
/// faded for `returnDelay`, so passing over it again doesn't make it flicker, and then comes back over
/// `returnDuration`. Coming back over it meanwhile fades it again from where it is.
struct HoverFade {
    static let fadeDuration: Duration = .milliseconds(500)
    static let returnDelay: Duration = .milliseconds(700)
    static let returnDuration: Duration = .milliseconds(200)
    /// The opacity of a faded buddy.
    static let fadedOpacity = 0.2

    var mode = HoverMode.stay
    /// How far the fade has gone: 0 solid, 1 faded.
    private(set) var progress = 0.0
    private(set) var isPointerInside = false
    /// Whether the buddy was clicked, dragged or ⌥ was pressed since the pointer came.
    private var isTouched = false
    /// Whether the button pressed on the buddy (`touch()`) hasn't been seen up yet: the buddy may be dragged.
    private var isDragging = false
    /// Whether the buddy was fading with the pointer over it at the last update.
    private var wasFading = false
    private var leftAt: ContinuousClock.Instant?
    private var lastUpdate: ContinuousClock.Instant?

    /// Takes the state of the pointer, the ⌥ key and the left mouse button at `now`.
    mutating func update(
        pointerInside: Bool, optionDown: Bool, buttonDown: Bool = false, at now: ContinuousClock.Instant
    ) {
        // A drag of the buddy keeps the pointer over it, even when a fast drag leaves the panel's frame behind. It lasts
        // from the touch until the button is first seen up, so a press elsewhere later doesn't count.
        isDragging = isDragging && buttonDown
        let pointerInside = pointerInside || isDragging
        let elapsed = lastUpdate.map { now - $0 } ?? .zero
        lastUpdate = now
        if pointerInside != isPointerInside {
            isPointerInside = pointerInside
            leftAt = pointerInside ? nil : now
            isTouched = isTouched && pointerInside
        }
        if optionDown && pointerInside {
            isTouched = true
        }
        defer { wasFading = fades && pointerInside }
        guard fades else {
            progress = 0
            return
        }
        if pointerInside {
            // Only the time it has been fading counts, not before the pointer came.
            if wasFading {
                progress = min(1, progress + elapsed / Self.fadeDuration)
            }
        } else if let leftAt {
            let returning = min(elapsed, now - leftAt - Self.returnDelay)
            if returning > .zero {
                progress = max(0, progress - returning / Self.returnDuration)
            }
        }
    }

    /// The buddy was clicked or dragged, so the pointer is over it: solid until the pointer leaves. Ignored in
    /// `stay`, where nothing watches the pointer leave.
    mutating func touch() {
        guard mode != .stay else { return }
        isTouched = true
        isDragging = true
        isPointerInside = true
        leftAt = nil
        progress = 0
    }

    /// Solid, with the pointer away, e.g. while the buddy can't be pointed at (it runs off the screen).
    mutating func reset() {
        self = HoverFade(mode: mode)
    }

    /// Whether the buddy fades at all: not in `stay`, and not while it is kept solid (touched).
    private var fades: Bool {
        mode != .stay && !isTouched
    }

    /// Whether pressing ⌥ now would keep the buddy solid: the pointer is over it, and it fades.
    var awaitsOption: Bool {
        isPointerInside && fades
    }

    var opacity: Double {
        // Exactly 1 and `fadedOpacity` at the ends.
        (1 - progress) + progress * Self.fadedOpacity
    }

    /// Whether clicks go through the buddy: only once it is faded completely, and not while it comes back.
    var letsClicksThrough: Bool {
        mode == .fadeAndClickThrough && progress == 1
    }

    /// Whether the opacity changes with the time alone: the buddy fades or comes back (not while it waits for
    /// `returnDelay`).
    var isChanging: Bool {
        guard fades else { return false }
        if isPointerInside {
            return progress < 1
        }
        guard progress > 0, let leftAt, let lastUpdate else { return false }
        return lastUpdate - leftAt >= Self.returnDelay
    }

    /// How long the buddy still waits for `returnDelay` with the pointer away before it comes back; `nil` while it
    /// doesn't wait.
    var remainingReturnDelay: Duration? {
        guard fades, !isPointerInside, progress > 0, let leftAt, let lastUpdate else { return nil }
        let remaining = Self.returnDelay - (lastUpdate - leftAt)
        return remaining > .zero ? remaining : nil
    }

    /// Whether nothing changes until the pointer comes over the buddy again: it is solid, and the pointer is away.
    var isSettled: Bool {
        progress == 0 && !isPointerInside
    }
}
