import CoreGraphics
import Foundation
import Testing

@testable import Buddr

struct PanelPositionsTests {
    private let builtIn = "BUILT-IN"
    private let external = "EXTERNAL"
    private let bottomRight = ScreenAnchor(horizontal: .right, vertical: .bottom, dx: 24, dy: 54)
    private let topLeft = ScreenAnchor(horizontal: .left, vertical: .top, dx: 100, dy: 10)
    private let builtInScreen = PanelPositions.Screen(
        display: "BUILT-IN", frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: CGRect(x: 0, y: 80, width: 1512, height: 870))

    @Test func aDragMakesItsDisplayThePreferredOne() {
        let positions = PanelPositions()
            .recording(bottomRight, on: builtIn)
            .recording(topLeft, on: external)

        #expect(positions.entries.map(\.display) == [external, builtIn])
        #expect(positions.entries.first?.anchor == topLeft)
    }

    @Test func aDragOnAKnownDisplayReplacesItsPosition() {
        let positions = PanelPositions()
            .recording(bottomRight, on: builtIn)
            .recording(topLeft, on: external)
            .recording(topLeft, on: builtIn)

        #expect(
            positions.entries == [.init(display: builtIn, anchor: topLeft), .init(display: external, anchor: topLeft)])
    }

    @Test func thePreferredDisplayWinsWhenItIsConnected() {
        let positions = PanelPositions().recording(bottomRight, on: builtIn).recording(topLeft, on: external)

        let placement = positions.placement(on: [builtIn, external])

        #expect(placement?.screen == 1)
        #expect(placement?.anchor == topLeft)
    }

    @Test func withoutThePreferredDisplayTheMostRecentConnectedOneIsUsed() {
        let positions = PanelPositions()
            .recording(topLeft, on: "OLDER")
            .recording(bottomRight, on: builtIn)
            .recording(topLeft, on: external)

        let placement = positions.placement(on: ["OLDER", builtIn])

        #expect(placement?.screen == 1)
        #expect(placement?.anchor == bottomRight)
    }

    @Test func withoutAnyKnownDisplayThePreferredPositionIsUsedOnThePrimaryScreen() {
        let positions = PanelPositions().recording(bottomRight, on: builtIn).recording(topLeft, on: external)

        let placement = positions.placement(on: ["PROJECTOR", "OTHER"])

        #expect(placement?.screen == 0)
        #expect(placement?.anchor == topLeft)
    }

    @Test func withoutPositionsOrScreensThereIsNoPlacement() {
        #expect(PanelPositions().placement(on: [builtIn]) == nil)
        #expect(PanelPositions().recording(topLeft, on: builtIn).placement(on: []) == nil)
    }

    @Test func aScreenWithoutUUIDIsNeverMatched() {
        let positions = PanelPositions().recording(topLeft, on: external)

        let placement = positions.placement(on: [nil, builtIn, external])

        #expect(placement?.screen == 2)
    }

    @Test func keepsTheTenMostRecentDisplays() {
        var positions = PanelPositions()
        for number in 1...12 {
            positions = positions.recording(topLeft, on: "D\(number)")
        }

        #expect(positions.entries.map(\.display) == (3...12).reversed().map { "D\($0)" })
        #expect(PanelPositions(entries: positions.entries + positions.entries).entries.count == PanelPositions.limit)
    }

    @Test func theBuddyComesBackWhenItsDisplayIsConnectedAgain() {
        let positions = PanelPositions().recording(bottomRight, on: builtIn).recording(topLeft, on: external)

        // Disconnected: the built-in display's own position.
        #expect(positions.placement(on: [builtIn])?.anchor == bottomRight)
        // Connected again without a drag meanwhile.
        #expect(positions.placement(on: [builtIn, external])?.screen == 1)
    }

    @Test func aDragWhileTheDisplayIsDisconnectedKeepsTheBuddyWhereItWasDragged() {
        let dragged = ScreenAnchor(horizontal: .left, vertical: .bottom, dx: 300, dy: 200)
        var positions = PanelPositions().recording(bottomRight, on: builtIn).recording(topLeft, on: external)

        positions = positions.recording(dragged, on: builtIn)

        let placement = positions.placement(on: [builtIn, external])
        #expect(placement?.screen == 0)
        #expect(placement?.anchor == dragged)
    }

    @Test func migratesAnOriginToTheDisplayShowingIt() {
        let screens = [
            builtInScreen,
            PanelPositions.Screen(
                display: external, frame: CGRect(x: 1512, y: 0, width: 1920, height: 1080),
                visibleFrame: CGRect(x: 1512, y: 0, width: 1920, height: 1055)),
        ]
        let frame = CGRect(x: 3200, y: 100, width: 132, height: 120)

        let positions = PanelPositions.migrating(frame: frame, screens: screens)

        #expect(
            positions.entries == [
                .init(display: external, anchor: ScreenAnchor(frame: frame, in: screens[1].visibleFrame))
            ])
    }

    @Test func migratesAnOffscreenOriginToTheNearestDisplay() {
        let positions = PanelPositions.migrating(
            frame: CGRect(x: 5000, y: 100, width: 132, height: 120), screens: [builtInScreen])

        #expect(positions.entries.map(\.display) == [builtIn])
    }

    @Test func migratesNothingWithoutAUUIDOrScreens() {
        let frame = CGRect(x: 100, y: 100, width: 132, height: 120)
        var screen = builtInScreen
        screen.display = nil

        #expect(PanelPositions.migrating(frame: frame, screens: [screen]) == PanelPositions())
        #expect(PanelPositions.migrating(frame: frame, screens: []) == PanelPositions())
    }

    @Test func encodesAndDecodes() throws {
        let positions = PanelPositions().recording(bottomRight, on: builtIn).recording(topLeft, on: external)

        let data = try JSONEncoder().encode(positions)

        #expect(try JSONDecoder().decode(PanelPositions.self, from: data) == positions)
    }
}
