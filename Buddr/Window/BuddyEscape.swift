import AppKit

/// Makes the buddy run off the screen while it should be away – a fullscreen window covers its display, or it hides
/// (`BuddyHiding`) – and come back once there is no reason left. Also switches buddies (`switchBuddy(to:)`): the
/// current one leaves like when it hides, and the new one comes back.
///
/// Running away: the current clip plays to its end, a startled hop (or a yawn when the buddy only hides), turning to the
/// nearer edge, running (walking) until the panel is off the screen, then the panel is hidden. Coming back: the panel
/// appears past the same edge and the buddy runs back home. The name plate is hidden from the start of the run until
/// the buddy is back. Each way is played to its end; a change of mind meanwhile is handled right after it. Without
/// animation (`AnimationMode.off`) or without any screen, the panel is just hidden and shown again.
@MainActor
final class BuddyEscape {
    private static let frameInterval: Duration = .milliseconds(16)

    private let panel: BuddyPanelController
    private let animation: BuddyAnimationDriver
    /// Why the buddy should be away; it is away while there is any.
    private var reasons: Set<Reason> = []
    /// The buddy to switch to once the current one is away.
    private var nextBuddy: Buddy?
    private var isAway = false
    private var task: Task<Void, Never>?
    /// Panel origin to come back to, kept from the start of an escape until the buddy is back.
    private var home: CGPoint?

    init(panel: BuddyPanelController, animation: BuddyAnimationDriver) {
        self.panel = panel
        self.animation = animation
    }

    /// Where the buddy belongs: its home while it is away or on the way, otherwise where the panel is.
    var homeFrame: NSRect {
        guard let home else { return panel.frame }
        return NSRect(origin: home, size: panel.frame.size)
    }

    /// Gives the buddy a new home (the displays have changed): while it is away or on the way, it comes back there;
    /// otherwise the panel jumps there at once.
    func moveHome(to origin: CGPoint) {
        if home != nil {
            home = origin
        } else {
            panel.setOrigin(origin)
        }
    }

    enum Reason: Hashable {
        case fullscreen
        case hiding
        #if DEBUG
            /// Sent away by hand from the debug section of the menu bar list.
            case debug(startled: Bool)
        #endif

        /// Whether the buddy leaves startled; it wanders off bored when no reason is.
        var startles: Bool {
            switch self {
            case .fullscreen: true
            case .hiding: false
            #if DEBUG
                case .debug(let startled): startled
            #endif
            }
        }
    }

    func setAway(_ away: Bool, for reason: Reason) {
        if away {
            reasons.insert(reason)
        } else {
            reasons.remove(reason)
        }
        update()
    }

    /// Shows `buddy` instead of the current one: the current one wanders off, the new one comes back. While the buddy
    /// is away for another reason, it is switched at once and the new one comes back with that reason gone.
    func switchBuddy(to buddy: Buddy) {
        nextBuddy = buddy.id == animation.buddy.id ? nil : buddy
        update()
    }

    private func update() {
        guard task == nil else { return }
        task = Task {
            while true {
                if isAway, let nextBuddy {
                    animation.setBuddy(nextBuddy)
                    self.nextBuddy = nil
                }
                guard wantsAway != isAway else { break }
                if wantsAway {
                    await runAway()
                } else {
                    await comeBack()
                }
            }
            task = nil
        }
    }

    private var wantsAway: Bool {
        !reasons.isEmpty || nextBuddy != nil
    }

    private func runAway() async {
        panel.setInteractive(false)
        guard runs else {
            hide()
            return
        }
        await animation.waitForCycleEnd()
        guard wantsAway else {
            // The reason went away before the clip ended.
            panel.setInteractive(true)
            return
        }
        // Hiding or making room for another buddy is no hurry: the buddy yawns and wanders off. A fullscreen window
        // startles it.
        let wandersOff = !reasons.contains(where: \.startles)
        if wandersOff {
            await animation.play(animation.buddy.escape[.yawn])
            guard wantsAway else {
                // Something happened during the yawn.
                animation.endScript()
                panel.setInteractive(true)
                return
            }
        } else {
            await animation.play(animation.buddy.escape[.startle])
        }
        // Read only now: the panel may have moved home on other displays (`moveHome(to:)`) during the clip.
        let frame = panel.frame
        guard let screen = panel.screen(for: frame) else {
            hide()
            return
        }
        // The plate stays home: it would be cut off at the screen edge, and it comes back after the buddy.
        panel.setNamePlateSuppressed(true)
        home = frame.origin
        let route = EscapeRoute(panelFrame: frame, screenFrame: screen.frame, pace: wandersOff ? .walk : .run)
        let towardsRight = route.edge == .right
        if towardsRight {
            await animation.play(animation.buddy.escape[.turn], mirrored: true)
        }
        animation.loop(animation.buddy.escape[wandersOff ? .walk : .run], mirrored: towardsRight)
        await move(from: route.home, to: route.away, duration: route.duration, easeOut: false)
        panel.setHidden(true)
        animation.endScript()
        isAway = true
    }

    /// Hides the panel right away, without running.
    private func hide() {
        home = panel.frame.origin
        panel.setHidden(true)
        isAway = true
    }

    private func comeBack() async {
        let homeFrame = homeFrame
        defer {
            // The displays changed on the way: the buddy jumps to its new home.
            if let home, home != homeFrame.origin {
                panel.setOrigin(home)
            }
            home = nil
            panel.setInteractive(true)
            panel.setNamePlateSuppressed(false)
            isAway = false
        }
        // The screen may have gone meanwhile; the buddy then comes back to the nearest one.
        guard let screen = panel.screen(for: homeFrame), let target = panel.onScreenOrigin(for: homeFrame) else {
            // No screen at all: just show the panel where it was.
            panel.setHidden(false)
            return
        }
        guard runs else {
            panel.setOrigin(target)
            panel.setHidden(false)
            return
        }
        let route = EscapeRoute(panelFrame: NSRect(origin: target, size: homeFrame.size), screenFrame: screen.frame)
        panel.setOrigin(route.away)
        panel.setHidden(false)
        animation.loop(animation.buddy.escape[.run], mirrored: route.edge == .left)
        await move(from: route.away, to: route.home, duration: route.duration, easeOut: true)
        await animation.play(animation.buddy.escape[.arrive])
        animation.endScript()
    }

    /// The buddy runs off the screen and back only while it is animated at all; read at the start of each way.
    private var runs: Bool {
        animation.animationMode != .off
    }

    /// Moves the panel horizontally in steps of one sprite pixel, checked ~60 times a second.
    private func move(from: CGPoint, to: CGPoint, duration: Duration, easeOut: Bool) async {
        let start = ContinuousClock.now
        var lastX: CGFloat?
        while true {
            let time = (ContinuousClock.now - start) / duration
            let x = EscapeRoute.x(from: from.x, to: to.x, time: time, step: CGFloat(panel.scale), easeOut: easeOut)
            if x != lastX {
                panel.setOrigin(CGPoint(x: x, y: from.y))
                lastX = x
            }
            if time >= 1 { return }
            try? await Task.sleep(for: Self.frameInterval)
        }
    }
}
