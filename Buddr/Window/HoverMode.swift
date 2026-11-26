/// What the buddy does while the pointer is over it, so it doesn't stand in the way of what is below.
enum HoverMode: String, CaseIterable, Sendable {
    /// Stays as it is.
    case stay
    /// Fades, but still takes clicks.
    case fade
    /// Fades, and once faded, clicks go through it to whatever is below.
    case fadeAndClickThrough
}
