import CoreGraphics
import Testing

@testable import Buddr

struct ScreenAnchorTests {
    private let visibleFrame = CGRect(x: 0, y: 80, width: 1512, height: 870)
    private let size = CGSize(width: 132, height: 120)

    private func anchor(at origin: CGPoint) -> ScreenAnchor {
        ScreenAnchor(frame: CGRect(origin: origin, size: size), in: visibleFrame)
    }

    @Test func anchorsToTheCornerNearestToThePanelsCenter() {
        let bottomLeft = anchor(at: CGPoint(x: 20, y: 110))
        #expect(bottomLeft == ScreenAnchor(horizontal: .left, vertical: .bottom, dx: 20, dy: 30))
        let topLeft = anchor(at: CGPoint(x: 20, y: 800))
        #expect(topLeft == ScreenAnchor(horizontal: .left, vertical: .top, dx: 20, dy: 950 - 920))
        let bottomRight = anchor(at: CGPoint(x: 1356, y: 110))
        #expect(bottomRight == ScreenAnchor(horizontal: .right, vertical: .bottom, dx: 1512 - 1488, dy: 30))
        let topRight = anchor(at: CGPoint(x: 1356, y: 800))
        #expect(topRight == ScreenAnchor(horizontal: .right, vertical: .top, dx: 24, dy: 30))
    }

    @Test func aPanelInTheMiddleAnchorsToTheBottomRightCorner() {
        let centered = anchor(at: CGPoint(x: 756 - 66, y: 515 - 60))
        #expect(centered.horizontal == .right)
        #expect(centered.vertical == .bottom)
    }

    @Test func originAtTheAnchorInTheSameFrameIsTheOriginalOne() {
        for origin in [
            CGPoint(x: 20, y: 110), CGPoint(x: 20, y: 800), CGPoint(x: 1356, y: 110), CGPoint(x: 700, y: 600),
        ] {
            #expect(anchor(at: origin).origin(size: size, in: visibleFrame) == origin)
        }
    }

    @Test func keepsTheDistanceFromTheBottomRightCornerWhenTheResolutionChanges() {
        let original = anchor(at: CGPoint(x: 1356, y: 140))
        let larger = CGRect(x: 0, y: 80, width: 1800, height: 1045)

        let origin = original.origin(size: size, in: larger)

        #expect(larger.maxX - (origin.x + size.width) == visibleFrame.maxX - (1356 + size.width))
        #expect(origin.y - larger.minY == 140 - visibleFrame.minY)
    }

    @Test func aLargerDockMovesThePanelUp() {
        let original = anchor(at: CGPoint(x: 1356, y: 110))
        let largerDock = CGRect(x: 0, y: 120, width: 1512, height: 830)

        #expect(original.origin(size: size, in: largerDock) == CGPoint(x: 1356, y: 150))
    }

    @Test func aPanelAnchoredToTheTopStaysBelowTheMenuBarOnAnotherScreen() {
        let original = anchor(at: CGPoint(x: 20, y: 800))
        let other = CGRect(x: 1512, y: 0, width: 1920, height: 1055)

        #expect(original.origin(size: size, in: other) == CGPoint(x: 1532, y: 1055 - 30 - 120))
    }
}
