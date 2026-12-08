import CoreGraphics

/// Where a panel sits on a screen, relative to the nearest corner of the screen's visible frame: how far its edges are
/// from the edges of that corner. A position kept this way survives a change of the resolution or of the Dock – the
/// panel keeps its distance from the corner.
struct ScreenAnchor: Codable, Equatable {
    enum Horizontal: String, Codable {
        case left, right
    }

    enum Vertical: String, Codable {
        case bottom, top
    }

    var horizontal: Horizontal
    var vertical: Vertical
    /// Distance of the panel's left (right) edge from the left (right) edge of the visible frame.
    var dx: CGFloat
    /// Distance of the panel's bottom (top) edge from the bottom (top) edge of the visible frame.
    var dy: CGFloat
}

extension ScreenAnchor {
    /// The anchor of a panel at `frame` in `visibleFrame`, to the corner nearest to the panel's center (ties: right,
    /// bottom – the default corner).
    init(frame: CGRect, in visibleFrame: CGRect) {
        horizontal = frame.midX < visibleFrame.midX ? .left : .right
        vertical = frame.midY > visibleFrame.midY ? .top : .bottom
        dx = horizontal == .left ? frame.minX - visibleFrame.minX : visibleFrame.maxX - frame.maxX
        dy = vertical == .bottom ? frame.minY - visibleFrame.minY : visibleFrame.maxY - frame.maxY
    }

    /// Origin of a panel of `size` at this anchor in `visibleFrame`. Not clamped: the panel may stick out of a frame
    /// smaller than the one it was anchored in.
    func origin(size: CGSize, in visibleFrame: CGRect) -> CGPoint {
        CGPoint(
            x: horizontal == .left ? visibleFrame.minX + dx : visibleFrame.maxX - dx - size.width,
            y: vertical == .bottom ? visibleFrame.minY + dy : visibleFrame.maxY - dy - size.height)
    }
}
