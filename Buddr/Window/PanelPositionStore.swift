import AppKit

/// Remembers where the user left the buddy on every display (`PanelPositions`), so it sits there again after the next
/// launch or when the display comes back.
struct PanelPositionStore {
    private static let key = "panelPositions"
    /// The single origin saved before there were positions per display; migrated once and removed.
    private static let legacyKey = "panelOrigin"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// The saved positions, empty if there are none or they can't be read. An origin saved by an older version is
    /// taken over for a panel of `panelSize` on the connected `screens` and removed; it is kept for the next launch
    /// while none of them can take it (no screens yet, or one without a UUID).
    func load(panelSize: CGSize, screens: [PanelPositions.Screen]) -> PanelPositions {
        if let data = defaults.data(forKey: Self.key) {
            return (try? JSONDecoder().decode(PanelPositions.self, from: data)) ?? PanelPositions()
        }
        guard let legacy = defaults.dictionary(forKey: Self.legacyKey) else { return PanelPositions() }
        guard let origin = CGPoint(dictionaryRepresentation: legacy as CFDictionary) else {
            defaults.removeObject(forKey: Self.legacyKey)
            return PanelPositions()
        }
        let positions = PanelPositions.migrating(frame: CGRect(origin: origin, size: panelSize), screens: screens)
        if positions != PanelPositions() {
            save(positions)
        }
        return positions
    }

    /// Saves `positions`; an origin saved by an older version is no longer needed then.
    func save(_ positions: PanelPositions) {
        guard let data = try? JSONEncoder().encode(positions) else { return }
        defaults.set(data, forKey: Self.key)
        defaults.removeObject(forKey: Self.legacyKey)
    }

    /// The connected screens, the primary one (with the menu bar) first.
    @MainActor
    static var screens: [PanelPositions.Screen] {
        NSScreen.screens.map {
            PanelPositions.Screen(display: display(of: $0), frame: $0.frame, visibleFrame: $0.visibleFrame)
        }
    }

    /// The UUID of the display showing `screen`, which stays the same when it is connected again (unlike its
    /// `CGDirectDisplayID`); `nil` when it can't be told.
    @MainActor
    static func display(of screen: NSScreen) -> String? {
        guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
            let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue()
        else { return nil }
        return CFUUIDCreateString(nil, uuid) as String?
    }
}
