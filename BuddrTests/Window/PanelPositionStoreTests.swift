import CoreGraphics
import Foundation
import Testing

@testable import Buddr

/// Uses one fixed defaults suite, cleared before every test (see `PreferencesTests`). Serialized because the tests
/// share it.
@Suite(.serialized)
struct PanelPositionStoreTests {
    private static let suiteName = "cz.jsyrovy.buddr.tests.positions"
    private let defaults: UserDefaults
    private let store: PanelPositionStore
    private let screens = [
        PanelPositions.Screen(
            display: "BUILT-IN", frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            visibleFrame: CGRect(x: 0, y: 80, width: 1512, height: 870))
    ]
    private let size = CGSize(width: 132, height: 120)

    init() {
        defaults = UserDefaults(suiteName: Self.suiteName)!
        defaults.removePersistentDomain(forName: Self.suiteName)
        store = PanelPositionStore(defaults: defaults)
    }

    @Test func savedPositionsAreLoaded() {
        let positions = PanelPositions().recording(
            ScreenAnchor(horizontal: .left, vertical: .top, dx: 10, dy: 20), on: "BUILT-IN")

        store.save(positions)

        #expect(store.load(panelSize: size, screens: screens) == positions)
    }

    @Test func nothingSavedIsNoPosition() {
        #expect(store.load(panelSize: size, screens: screens) == PanelPositions())
    }

    @Test func unreadablePositionsAreNoPosition() {
        defaults.set(Data("nonsense".utf8), forKey: "panelPositions")

        #expect(store.load(panelSize: size, screens: screens) == PanelPositions())
    }

    @Test func migratesTheOldOriginOnceAndRemovesIt() {
        let origin = CGPoint(x: 1356, y: 140)
        defaults.set(origin.dictionaryRepresentation, forKey: "panelOrigin")

        let positions = store.load(panelSize: size, screens: screens)

        let anchor = ScreenAnchor(frame: CGRect(origin: origin, size: size), in: screens[0].visibleFrame)
        #expect(positions == PanelPositions().recording(anchor, on: "BUILT-IN"))
        #expect(defaults.object(forKey: "panelOrigin") == nil)
        // Saved under the new key: read again without screens to migrate on.
        #expect(store.load(panelSize: size, screens: []) == positions)
    }

    @Test func theOldOriginIsKeptWhileNoScreenCanTakeItOver() {
        let origin = CGPoint(x: 1356, y: 140)
        defaults.set(origin.dictionaryRepresentation, forKey: "panelOrigin")

        #expect(store.load(panelSize: size, screens: []) == PanelPositions())
        #expect(defaults.object(forKey: "panelOrigin") != nil)

        // The next launch, with the screen there.
        let anchor = ScreenAnchor(frame: CGRect(origin: origin, size: size), in: screens[0].visibleFrame)
        #expect(store.load(panelSize: size, screens: screens) == PanelPositions().recording(anchor, on: "BUILT-IN"))
    }

    @Test func savingRemovesTheOldOrigin() {
        defaults.set(CGPoint(x: 1, y: 2).dictionaryRepresentation, forKey: "panelOrigin")

        store.save(PanelPositions())

        #expect(defaults.object(forKey: "panelOrigin") == nil)
    }

    @Test func anOldValueThatIsNoPointIsRemoved() {
        defaults.set(["x": "left"], forKey: "panelOrigin")

        #expect(store.load(panelSize: size, screens: screens) == PanelPositions())
        #expect(defaults.object(forKey: "panelOrigin") == nil)
    }
}
