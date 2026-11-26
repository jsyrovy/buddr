import AppKit

/// Fades the buddy while the pointer is over it (`HoverFade`). Started when the pointer comes over the panel
/// (`pointerEntered()`, from its tracking area), when the buddy is clicked, and when fading is switched on or the
/// buddy is back (the pointer may be over it already, without an event). From then on it reads the pointer, the mouse
/// button and the ⌥ key itself, since a panel that lets clicks through gets no mouse events at all, until the buddy is
/// solid again with the pointer away. While it is settled, nothing runs.
@MainActor
final class BuddyHover {
    /// How often the opacity changes while the buddy fades or comes back.
    private static let frameInterval: Duration = .milliseconds(16)
    /// How often the pointer is read while nothing else changes, e.g. while the buddy is faded; the tolerance lets the
    /// system coalesce these wakeups.
    private static let pollInterval: Duration = .milliseconds(100)
    private static let pollTolerance: Duration = .milliseconds(30)
    /// How often the ⌥ key is read while pressing it would keep the buddy solid: often enough to catch a short tap.
    private static let optionInterval: Duration = .milliseconds(40)

    /// Where the pointer counts as over the buddy, in screen coordinates.
    var area: @MainActor () -> NSRect = { .zero }
    /// Called with the opacity and whether clicks go through the buddy, whenever either changes.
    var onChange: (@MainActor (_ opacity: Double, _ letsClicksThrough: Bool) -> Void)?

    private var fade = HoverFade()
    /// Off while the buddy can't be pointed at (it runs off the screen or is away).
    private var isEnabled = true
    private var task: Task<Void, Never>?
    private var applied = (opacity: 1.0, letsClicksThrough: false)

    func setMode(_ mode: HoverMode) {
        fade.mode = mode
        if mode == .stay {
            fade.reset()
            apply()
        } else {
            start()
        }
    }

    /// Turns fading off (solid at once) while the buddy can't be pointed at, or on again.
    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        if enabled {
            start()
        } else {
            fade.reset()
            apply()
        }
    }

    /// The pointer came over the buddy.
    func pointerEntered() {
        start()
    }

    /// The buddy was clicked or dragged: solid until the pointer leaves.
    func touched() {
        fade.touch()
        apply()
        start()
    }

    /// Starts reading the pointer, unless it is read already; the first step ends it again when the pointer is away.
    private func start() {
        guard isEnabled, fade.mode != .stay, task == nil else { return }
        task = Task {
            while let next = step() {
                try? await Task.sleep(for: next.interval, tolerance: next.tolerance)
            }
            task = nil
        }
    }

    /// Reads the pointer and the ⌥ key; returns how long to wait for the next step, `nil` once settled or while
    /// nothing fades (`start()` starts again).
    private func step() -> (interval: Duration, tolerance: Duration?)? {
        guard isEnabled, fade.mode != .stay else { return nil }
        fade.update(
            pointerInside: area().contains(NSEvent.mouseLocation),
            optionDown: NSEvent.modifierFlags.contains(.option), buttonDown: NSEvent.pressedMouseButtons & 1 != 0,
            at: .now)
        apply()
        if fade.isSettled {
            return nil
        }
        if fade.isChanging {
            return (Self.frameInterval, nil)
        }
        if fade.awaitsOption {
            return (Self.optionInterval, nil)
        }
        // The return starts on time rather than with a jump at the next poll.
        if let wait = fade.remainingReturnDelay, wait <= Self.pollInterval + Self.pollTolerance {
            return (wait, nil)
        }
        return (Self.pollInterval, Self.pollTolerance)
    }

    private func apply() {
        let state = (opacity: fade.opacity, letsClicksThrough: fade.letsClicksThrough)
        guard state != applied else { return }
        applied = state
        onChange?(state.opacity, state.letsClicksThrough)
    }
}
