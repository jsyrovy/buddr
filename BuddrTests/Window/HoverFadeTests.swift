import Testing

@testable import Buddr

struct HoverFadeTests {
    private let start = ContinuousClock.now

    private func at(_ milliseconds: Int) -> ContinuousClock.Instant {
        start + .milliseconds(milliseconds)
    }

    private func fade(_ mode: HoverMode) -> HoverFade {
        var fade = HoverFade()
        fade.mode = mode
        return fade
    }

    @Test func staysSolidInStayMode() {
        var fade = fade(.stay)
        fade.update(pointerInside: true, optionDown: false, at: at(0))
        fade.update(pointerInside: true, optionDown: false, at: at(1000))

        #expect(fade.opacity == 1)
        #expect(!fade.letsClicksThrough)
        #expect(!fade.isChanging)
    }

    @Test func fadesGraduallyWhileThePointerIsOver() {
        var fade = fade(.fade)
        fade.update(pointerInside: true, optionDown: false, at: at(0))
        #expect(fade.opacity == 1)
        #expect(fade.isChanging)

        fade.update(pointerInside: true, optionDown: false, at: at(250))
        #expect(fade.progress == 0.5)
        #expect(abs(fade.opacity - (1 + HoverFade.fadedOpacity) / 2) < 1e-9)

        fade.update(pointerInside: true, optionDown: false, at: at(600))
        #expect(fade.opacity == HoverFade.fadedOpacity)
        #expect(!fade.isChanging)
        #expect(!fade.isSettled)
    }

    @Test func theTimeBeforeThePointerCameDoesNotCount() {
        var fade = fade(.fade)
        fade.update(pointerInside: false, optionDown: false, at: at(0))
        #expect(fade.isSettled)

        fade.update(pointerInside: true, optionDown: false, at: at(5000))

        #expect(fade.progress == 0)
    }

    @Test func letsClicksThroughOnlyOnceFadedInClickThroughMode() {
        var clickThrough = fade(.fadeAndClickThrough)
        var fadeOnly = fade(.fade)
        for milliseconds in [0, 400] {
            clickThrough.update(pointerInside: true, optionDown: false, at: at(milliseconds))
            fadeOnly.update(pointerInside: true, optionDown: false, at: at(milliseconds))
        }
        #expect(!clickThrough.letsClicksThrough)

        clickThrough.update(pointerInside: true, optionDown: false, at: at(500))
        fadeOnly.update(pointerInside: true, optionDown: false, at: at(500))

        #expect(clickThrough.letsClicksThrough)
        #expect(!fadeOnly.letsClicksThrough)
    }

    @Test func aTouchKeepsItSolidUntilThePointerLeaves() {
        var fade = fade(.fadeAndClickThrough)
        fade.update(pointerInside: true, optionDown: false, at: at(0))
        fade.update(pointerInside: true, optionDown: false, at: at(300))

        fade.touch()
        #expect(fade.opacity == 1)
        fade.update(pointerInside: true, optionDown: false, at: at(2000))
        #expect(fade.opacity == 1)
        #expect(!fade.isChanging)
        #expect(!fade.isSettled)

        // Away and back: it fades again.
        fade.update(pointerInside: false, optionDown: false, at: at(2100))
        #expect(fade.isSettled)
        fade.update(pointerInside: true, optionDown: false, at: at(2200))
        fade.update(pointerInside: true, optionDown: false, at: at(2700))
        #expect(fade.letsClicksThrough)
    }

    @Test func aTouchMeansThePointerIsOverIt() {
        var fade = fade(.fade)
        fade.touch()
        #expect(fade.isPointerInside)
        #expect(!fade.isSettled)

        fade.update(pointerInside: false, optionDown: false, at: at(0))
        #expect(fade.isSettled)
        fade.update(pointerInside: true, optionDown: false, at: at(100))
        fade.update(pointerInside: true, optionDown: false, at: at(600))
        #expect(fade.opacity == HoverFade.fadedOpacity)
    }

    @Test func aDragKeepsThePointerOverItWhenThePanelLagsBehind() {
        var fade = fade(.fadeAndClickThrough)
        fade.update(pointerInside: true, optionDown: false, at: at(0))
        fade.touch()

        fade.update(pointerInside: false, optionDown: false, buttonDown: true, at: at(100))
        fade.update(pointerInside: true, optionDown: false, buttonDown: true, at: at(200))
        fade.update(pointerInside: true, optionDown: false, at: at(1000))
        #expect(fade.opacity == 1)

        // Once the pointer has left, a button pressed elsewhere doesn't count.
        fade.update(pointerInside: false, optionDown: false, at: at(1100))
        fade.update(pointerInside: false, optionDown: false, buttonDown: true, at: at(1200))
        #expect(fade.isSettled)
    }

    @Test func aPressElsewhereAfterTheTouchIsNotADrag() {
        var fade = fade(.fadeAndClickThrough)
        fade.update(pointerInside: true, optionDown: false, at: at(0))
        fade.touch()
        // Released on the buddy; the next press is elsewhere, before an update saw the pointer leave.
        fade.update(pointerInside: true, optionDown: false, at: at(100))

        fade.update(pointerInside: false, optionDown: false, buttonDown: true, at: at(200))

        #expect(fade.isSettled)
        fade.update(pointerInside: true, optionDown: false, buttonDown: true, at: at(300))
        fade.update(pointerInside: true, optionDown: false, at: at(800))
        #expect(fade.letsClicksThrough)
    }

    @Test func aTouchInStayModeIsForgotten() {
        var fade = fade(.stay)
        fade.touch()
        #expect(fade.isSettled)

        fade.mode = .fade
        fade.update(pointerInside: true, optionDown: false, at: at(0))
        fade.update(pointerInside: true, optionDown: false, at: at(500))

        #expect(fade.opacity == HoverFade.fadedOpacity)
    }

    @Test func aPressOfOptionKeepsItSolidUntilThePointerLeaves() {
        var fade = fade(.fadeAndClickThrough)
        fade.update(pointerInside: true, optionDown: false, at: at(0))
        fade.update(pointerInside: true, optionDown: false, at: at(500))
        #expect(fade.letsClicksThrough)
        #expect(fade.awaitsOption)

        fade.update(pointerInside: true, optionDown: true, at: at(600))
        #expect(fade.opacity == 1)
        #expect(!fade.letsClicksThrough)
        #expect(!fade.awaitsOption)

        // Released: it stays solid, so it can be dragged without ⌥.
        fade.update(pointerInside: true, optionDown: false, at: at(700))
        fade.update(pointerInside: true, optionDown: false, at: at(2000))
        #expect(fade.opacity == 1)
        #expect(!fade.isChanging)

        // Away and back: it fades again.
        fade.update(pointerInside: false, optionDown: false, at: at(2100))
        #expect(fade.isSettled)
        fade.update(pointerInside: true, optionDown: false, at: at(2200))
        fade.update(pointerInside: true, optionDown: false, at: at(2700))
        #expect(fade.letsClicksThrough)
    }

    @Test func optionWithThePointerAwayDoesNothing() {
        var fade = fade(.fade)
        fade.update(pointerInside: true, optionDown: false, at: at(0))
        fade.update(pointerInside: true, optionDown: false, at: at(500))
        fade.update(pointerInside: false, optionDown: false, at: at(600))
        #expect(!fade.awaitsOption)

        fade.update(pointerInside: false, optionDown: true, at: at(700))
        #expect(fade.opacity == HoverFade.fadedOpacity)
        fade.update(pointerInside: true, optionDown: false, at: at(800))
        #expect(fade.opacity == HoverFade.fadedOpacity)
    }

    @Test func comesBackAfterTheDelayOnceThePointerLeft() {
        var fade = fade(.fadeAndClickThrough)
        fade.update(pointerInside: true, optionDown: false, at: at(0))
        fade.update(pointerInside: true, optionDown: false, at: at(500))

        #expect(fade.remainingReturnDelay == nil)

        fade.update(pointerInside: false, optionDown: false, at: at(600))
        #expect(fade.remainingReturnDelay == HoverFade.returnDelay)
        fade.update(pointerInside: false, optionDown: false, at: at(1200))
        // Still waiting: faded, and clicks still go through.
        #expect(fade.letsClicksThrough)
        #expect(!fade.isChanging)

        #expect(fade.remainingReturnDelay == .milliseconds(100))

        // 1300 ms is the end of the delay; the return counts from there, not from the previous update.
        fade.update(pointerInside: false, optionDown: false, at: at(1400))
        #expect(fade.progress == 0.5)
        #expect(fade.remainingReturnDelay == nil)
        #expect(!fade.letsClicksThrough)
        #expect(fade.isChanging)

        fade.update(pointerInside: false, optionDown: false, at: at(1600))
        #expect(fade.progress == 0)
        #expect(fade.isSettled)
    }

    @Test func comingBackOverItDuringTheReturnFadesFromWhereItIs() {
        var fade = fade(.fade)
        fade.update(pointerInside: true, optionDown: false, at: at(0))
        fade.update(pointerInside: true, optionDown: false, at: at(500))
        fade.update(pointerInside: false, optionDown: false, at: at(500))
        fade.update(pointerInside: false, optionDown: false, at: at(1300))
        #expect(fade.progress == 0.5)

        fade.update(pointerInside: true, optionDown: false, at: at(1400))
        #expect(fade.progress == 0.5)
        fade.update(pointerInside: true, optionDown: false, at: at(1525))
        #expect(fade.progress == 0.75)
    }

    @Test func switchingToStayMakesItSolidAtOnce() {
        var fade = fade(.fade)
        fade.update(pointerInside: true, optionDown: false, at: at(0))
        fade.update(pointerInside: true, optionDown: false, at: at(500))

        fade.mode = .stay
        fade.update(pointerInside: true, optionDown: false, at: at(600))

        #expect(fade.opacity == 1)
    }

    @Test func resetForgetsThePointerAndKeepsTheMode() {
        var fade = fade(.fadeAndClickThrough)
        fade.update(pointerInside: true, optionDown: false, at: at(0))
        fade.update(pointerInside: true, optionDown: false, at: at(500))

        fade.reset()

        #expect(fade.mode == .fadeAndClickThrough)
        #expect(fade.opacity == 1)
        #expect(!fade.isPointerInside)
        #expect(fade.isSettled)
        // The pointer still over it counts as coming again.
        fade.update(pointerInside: true, optionDown: false, at: at(5000))
        #expect(fade.progress == 0)
        #expect(fade.isChanging)
    }
}
