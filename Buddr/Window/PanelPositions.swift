import CoreGraphics

/// Where the user left the buddy on every display, the most recent drag first: the display of the last drag is the
/// preferred one. Displays are named by their UUID (`PanelPositionStore.display(of:)`); at most `limit` are kept, so
/// projectors don't pile up.
struct PanelPositions: Codable, Equatable {
    static let limit = 10

    struct Entry: Codable, Equatable {
        var display: String
        var anchor: ScreenAnchor
    }

    /// A connected screen: its display (`nil` when it has no UUID) and frames, in the order of `NSScreen.screens`.
    struct Screen {
        var display: String?
        var frame: CGRect
        var visibleFrame: CGRect
    }

    /// The most recent drag first.
    private(set) var entries: [Entry]

    init(entries: [Entry] = []) {
        self.entries = Array(entries.prefix(Self.limit))
    }

    /// The positions after a drag ended at `anchor` on `display`, which becomes the preferred one.
    func recording(_ anchor: ScreenAnchor, on display: String) -> PanelPositions {
        PanelPositions(
            entries: [Entry(display: display, anchor: anchor)] + entries.filter { $0.display != display })
    }

    /// Where the buddy goes on the connected `screens` (their displays, the primary one first): the position on the
    /// most recently used of them; without any, the preferred display's position on the primary screen. `nil` without
    /// positions or screens.
    func placement(on screens: [String?]) -> (screen: Int, anchor: ScreenAnchor)? {
        for entry in entries {
            if let index = screens.firstIndex(of: entry.display) {
                return (index, entry.anchor)
            }
        }
        guard let preferred = entries.first, !screens.isEmpty else { return nil }
        return (0, preferred.anchor)
    }

    /// Positions from the single origin saved before there were positions per display: the anchor on the screen
    /// showing the panel at `frame`, or the nearest one. Empty when that screen has no UUID.
    static func migrating(frame: CGRect, screens: [Screen]) -> PanelPositions {
        guard let index = ScreenGeometry.screen(for: frame, in: screens.map(\.frame)),
            let display = screens[index].display
        else { return PanelPositions() }
        return PanelPositions().recording(
            ScreenAnchor(frame: frame, in: screens[index].visibleFrame), on: display)
    }
}
