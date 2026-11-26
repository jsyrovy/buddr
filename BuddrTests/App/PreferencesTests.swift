import Foundation
import Testing

@testable import Buddr

/// Uses one fixed defaults suite, cleared before every test: removing a domain leaves its (empty) plist behind, so a
/// suite per test would pile up files in `~/Library/Preferences`. Serialized because the tests share it.
@MainActor
@Suite(.serialized)
struct PreferencesTests {
    private static let suiteName = "cz.jsyrovy.buddr.tests"
    private let defaults: UserDefaults

    init() {
        defaults = UserDefaults(suiteName: Self.suiteName)!
        defaults.removePersistentDomain(forName: Self.suiteName)
    }

    @Test func watchesRemoteMachinesByDefault() {
        #expect(Preferences(defaults: defaults).watchesRemoteMachines)
    }

    @Test func doesNotCheckForUpdatesByDefault() {
        let preferences = Preferences(defaults: defaults)
        #expect(!preferences.checksForUpdates)

        preferences.checksForUpdates = true

        #expect(Preferences(defaults: defaults).checksForUpdates)
    }

    @Test func changeIsSavedAndReported() {
        let preferences = Preferences(defaults: defaults)
        var changes = 0
        preferences.onChange = { changes += 1 }

        preferences.watchesRemoteMachines = false

        #expect(changes == 1)
        #expect(!Preferences(defaults: defaults).watchesRemoteMachines)
    }

    @Test func showsTheSheepByDefault() {
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.buddyChoice == .one(.sheep))
        #expect(preferences.buddyTurnMinutes == Preferences.defaultBuddyTurnMinutes)
        #expect(preferences.buddyAtLaunch == .sheep)
    }

    @Test func buddyChoiceIsSavedAndReported() {
        let preferences = Preferences(defaults: defaults)
        var changes = 0
        preferences.onChange = { changes += 1 }

        preferences.buddyChoice = .one(.rainbowCat)
        #expect(Preferences(defaults: defaults).buddyChoice == .one(.rainbowCat))
        preferences.buddyChoice = .takingTurns
        preferences.buddyTurnMinutes = 15

        #expect(changes == 3)
        let saved = Preferences(defaults: defaults)
        #expect(saved.buddyChoice == .takingTurns)
        #expect(saved.buddyTurnMinutes == 15)
    }

    @Test func invalidSavedBuddyChoiceFallsBackToTheDefaults() {
        defaults.set("unicorn", forKey: "buddy")
        defaults.set(7, forKey: "buddyTurnMinutes")
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.buddyChoice == .one(.sheep))
        #expect(preferences.buddyTurnMinutes == Preferences.defaultBuddyTurnMinutes)
    }

    @Test func shownBuddyIsSavedWithoutReportingAChange() {
        let preferences = Preferences(defaults: defaults)
        var changes = 0
        preferences.onChange = { changes += 1 }

        preferences.shownBuddy = .rainbowCat

        #expect(changes == 0)
        #expect(Preferences(defaults: defaults).shownBuddy == .rainbowCat)
    }

    @Test func buddyAtLaunchIsTheChosenOneOrTheOneShownLast() {
        let preferences = Preferences(defaults: defaults)
        preferences.shownBuddy = .rainbowCat
        #expect(preferences.buddyAtLaunch == .sheep)
        preferences.buddyChoice = .takingTurns
        #expect(preferences.buddyAtLaunch == .rainbowCat)
        defaults.set("unicorn", forKey: "shownBuddy")
        #expect(Preferences(defaults: defaults).buddyAtLaunch == .sheep)
    }

    @Test func readsAllBackendsByDefault() {
        #expect(Preferences(defaults: defaults).backends == [.herdr, .hc, .rex])
    }

    @Test func backendsAreSavedAndReported() {
        let preferences = Preferences(defaults: defaults)
        var changes = 0
        preferences.onChange = { changes += 1 }

        preferences.setBackend(.hc, read: false)
        preferences.setBackend(.herdr, read: false)

        #expect(changes == 2)
        #expect(preferences.backends == [.rex])
        #expect(Preferences(defaults: defaults).backends == [.rex])

        preferences.setBackend(.herdr, read: true)

        #expect(changes == 3)
        #expect(Preferences(defaults: defaults).backends == [.herdr, .rex])
        #expect(defaults.stringArray(forKey: "agentBackends") == ["herdr", "rex"])
    }

    @Test func theLastBackendCantBeDropped() {
        let preferences = Preferences(defaults: defaults)
        preferences.setBackend(.herdr, read: false)
        #expect(preferences.canStopReading(.rex))
        preferences.setBackend(.rex, read: false)
        #expect(!preferences.canStopReading(.hc))
        var changes = 0
        preferences.onChange = { changes += 1 }

        preferences.setBackend(.hc, read: false)

        #expect(changes == 0)
        #expect(preferences.backends == [.hc])
    }

    @Test(
        arguments: [
            ("herdr", [.herdr]), ("hc", [.hc]), ("rex", [.rex]), ("all", Backend.all), ("both", Backend.all),
        ] as [(String, Set<Backend>)])
    func backendChoiceSavedAsAStringIsRead(saved: String, backends: Set<Backend>) {
        // Saved before the backends were checkboxes; `both` while there were only herdr and hc.
        defaults.set(saved, forKey: "agentBackends")
        #expect(Preferences(defaults: defaults).backends == backends)
    }

    @Test func unknownSavedBackendsAreIgnored() {
        defaults.set(["rex", "everything"], forKey: "agentBackends")
        #expect(Preferences(defaults: defaults).backends == [.rex])
        defaults.set(["everything"], forKey: "agentBackends")
        #expect(Preferences(defaults: defaults).backends == Backend.all)
        defaults.set(42, forKey: "agentBackends")
        #expect(Preferences(defaults: defaults).backends == Backend.all)
    }

    @Test func animatesAlwaysByDefault() {
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.animationMode == .always)
        #expect(preferences.animationSeconds == Preferences.defaultAnimationSeconds)
    }

    @Test func animationIsSavedAndReported() {
        let preferences = Preferences(defaults: defaults)
        var changes = 0
        preferences.onChange = { changes += 1 }

        preferences.animationMode = .onChange
        preferences.animationSeconds = 30

        #expect(changes == 2)
        let reloaded = Preferences(defaults: defaults)
        #expect(reloaded.animationMode == .onChange)
        #expect(reloaded.animationSeconds == 30)
    }

    @Test func invalidSavedAnimationFallsBackToTheDefaults() {
        defaults.set("sometimes", forKey: "animationMode")
        defaults.set(7, forKey: "animationDurationSeconds")

        let preferences = Preferences(defaults: defaults)

        #expect(preferences.animationMode == .always)
        #expect(preferences.animationSeconds == Preferences.defaultAnimationSeconds)
    }

    @Test func neverHidesByDefault() {
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.hideMode == .never)
        #expect(preferences.hideMinutes == Preferences.defaultHideMinutes)
    }

    @Test func hidingIsSavedAndReported() {
        let preferences = Preferences(defaults: defaults)
        var changes = 0
        preferences.onChange = { changes += 1 }

        preferences.hideMode = .unlessNeeded
        preferences.hideMinutes = 15

        #expect(changes == 2)
        let reloaded = Preferences(defaults: defaults)
        #expect(reloaded.hideMode == .unlessNeeded)
        #expect(reloaded.hideMinutes == 15)
    }

    @Test func invalidSavedHidingFallsBackToTheDefaults() {
        defaults.set("sometimes", forKey: "hideMode")
        defaults.set(7, forKey: "hideAfterMinutes")

        let preferences = Preferences(defaults: defaults)

        #expect(preferences.hideMode == .never)
        #expect(preferences.hideMinutes == Preferences.defaultHideMinutes)
    }

    @Test func staysUnderThePointerByDefault() {
        #expect(Preferences(defaults: defaults).hoverMode == .stay)
    }

    @Test func hoverModeIsSavedAndReported() {
        let preferences = Preferences(defaults: defaults)
        var changes = 0
        preferences.onChange = { changes += 1 }

        preferences.hoverMode = .fadeAndClickThrough

        #expect(changes == 1)
        #expect(Preferences(defaults: defaults).hoverMode == .fadeAndClickThrough)
    }

    @Test func invalidSavedHoverModeFallsBackToTheDefault() {
        defaults.set("vanish", forKey: "hoverMode")

        #expect(Preferences(defaults: defaults).hoverMode == .stay)
    }

    // MARK: Name plate

    @Test func showsTheWholeNamePlateByDefault() {
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.showsNamePlate)
        #expect(preferences.namePlateFields == NamePlate.Field.all)
        #expect(preferences.shownNamePlateFields == NamePlate.Field.all)
    }

    @Test func namePlateIsSavedAndReported() {
        let preferences = Preferences(defaults: defaults)
        var changes = 0
        preferences.onChange = { changes += 1 }

        preferences.setNamePlate(.machine, shown: false)
        preferences.showsNamePlate = false

        #expect(changes == 2)
        #expect(preferences.shownNamePlateFields.isEmpty)
        let reloaded = Preferences(defaults: defaults)
        #expect(!reloaded.showsNamePlate)
        #expect(reloaded.namePlateFields == [.workspace, .title])
    }

    @Test func hidingTheLastPartTurnsTheNamePlateOffWithAllPartsForLater() {
        let preferences = Preferences(defaults: defaults)
        preferences.setNamePlate(.machine, shown: false)
        preferences.setNamePlate(.workspace, shown: false)

        preferences.setNamePlate(.title, shown: false)

        #expect(!preferences.showsNamePlate)
        #expect(preferences.namePlateFields == NamePlate.Field.all)
        preferences.showsNamePlate = true
        #expect(preferences.shownNamePlateFields == NamePlate.Field.all)
    }

    @Test func turningTheNamePlateOnKeepsTheChosenParts() {
        let preferences = Preferences(defaults: defaults)
        preferences.setNamePlate(.machine, shown: false)
        preferences.showsNamePlate = false

        preferences.showsNamePlate = true

        #expect(preferences.namePlateFields == [.workspace, .title])
        preferences.setNamePlate(.machine, shown: true)
        #expect(preferences.namePlateFields == NamePlate.Field.all)
    }

    @Test func invalidSavedNamePlatePartsFallBackToAll() {
        defaults.set(["badge"], forKey: "namePlateFields")
        #expect(Preferences(defaults: defaults).namePlateFields == NamePlate.Field.all)
        defaults.set(["title", "badge"], forKey: "namePlateFields")
        #expect(Preferences(defaults: defaults).namePlateFields == [.title])
    }
}
