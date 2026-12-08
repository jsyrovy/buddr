import AppKit
import os

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let logger = Logger(subsystem: "cz.jsyrovy.buddr", category: "app")

    let preferences = Preferences()
    let snapshots = SnapshotStore()
    let hiding = BuddyHiding()
    let updates = UpdateChecker()
    #if DEBUG
        let debug = DebugControls()
    #endif

    private var animation: BuddyAnimationDriver?
    private var turns: BuddyTurns?
    private var panelController: BuddyPanelController?
    private var agentMonitor: AgentMonitor?
    private var fullscreenMonitor: FullscreenMonitor?
    private var escape: BuddyEscape?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Self.logger.info("Buddr \(RuntimeEnvironment.versionDescription, privacy: .public)")
        let buddy = preferences.buddyAtLaunch
        preferences.shownBuddy = buddy
        let animation = BuddyAnimationDriver(animator: BuddyAnimator(buddy: buddy.buddy))
        animation.start()
        self.animation = animation

        let panelController = BuddyPanelController(animation: animation)
        let hiding = hiding
        panelController.onClick = {
            animation.interject(animation.buddy.petted)
            hiding.restartCountdown()
        }
        panelController.show()
        self.panelController = panelController

        let escape = BuddyEscape(panel: panelController, animation: animation)
        self.escape = escape

        panelController.onScreensChanged = { escape.moveHome(to: $0) }

        let fullscreenMonitor = FullscreenMonitor(buddyFrame: { escape.homeFrame }) { fullscreen in
            escape.setAway(fullscreen, for: .fullscreen)
        }
        fullscreenMonitor.start()
        self.fullscreenMonitor = fullscreenMonitor

        hiding.onChange = { hidden in
            escape.setAway(hidden, for: .hiding)
        }

        let preferences = preferences
        let turns = BuddyTurns(current: buddy)
        self.turns = turns
        turns.onChange = { buddy in
            preferences.shownBuddy = buddy
            escape.switchBuddy(to: buddy.buddy)
        }
        let snapshots = snapshots
        #if DEBUG
            let debug = debug
        #endif
        var attention = AttentionTracker()
        let applyStatus: @MainActor () -> Void = {
            let snapshot = snapshots.snapshot ?? .empty
            var status = snapshot.status
            #if DEBUG
                status = debug.statusOverride ?? status
            #endif
            animation.setStatus(status)
            hiding.setStatus(status)
            turns.setStatus(status)
            var plate = attention.update(with: snapshot, status: status)
            #if DEBUG
                plate = debug.namePlate(plate, for: status)
            #endif
            panelController.setNamePlate(plate)
            if attention.hasNewArrivals {
                // Even when the aggregated status stays the same.
                animation.replay()
            }
        }
        #if DEBUG
            debug.animation = animation
            debug.escape = escape
            debug.onChange = applyStatus
        #endif
        let agentMonitor = AgentMonitor { snapshot in
            snapshots.snapshot = snapshot
            applyStatus()
        }
        let updates = updates
        let applyPreferences: @MainActor @Sendable () -> Void = {
            agentMonitor.configure(
                backends: preferences.backends,
                watchesRemoteMachines: preferences.watchesRemoteMachines)
            animation.setAnimation(preferences.animationMode, for: .seconds(preferences.animationSeconds))
            hiding.setMode(preferences.hideMode, after: .seconds(preferences.hideMinutes * 60))
            turns.setChoice(preferences.buddyChoice, every: .seconds(preferences.buddyTurnMinutes * 60))
            panelController.setNamePlateFields(preferences.shownNamePlateFields)
            panelController.setHoverMode(preferences.hoverMode)
            updates.setDaily(preferences.checksForUpdates)
        }
        applyPreferences()
        preferences.onChange = applyPreferences
        agentMonitor.start()
        self.agentMonitor = agentMonitor
    }

    func agentListOpened() {
        agentMonitor?.refresh()
    }
}
