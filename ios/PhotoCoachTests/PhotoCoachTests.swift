import Testing
@testable import PhotoCoach

// Smoke test: proves the Swift Testing target builds against the app module.
@Test @MainActor func appModuleLoads() {
    _ = ContentView()
}

@Test func warmStartLogsOncePerReturnFromBackground() {
    let t = ContinuousClock.now
    var clock = WarmStartClock()

    // Cold launch: a foreground notification with no prior background must not arm.
    clock.willEnterForeground(at: t)
    #expect(clock.frameArrived(at: t) == nil)

    clock.didEnterBackground()
    #expect(clock.frameArrived(at: t) == nil) // late frame from before backgrounding
    clock.willEnterForeground(at: t)
    #expect(clock.frameArrived(at: t + .milliseconds(250)) == .milliseconds(250))
    #expect(clock.frameArrived(at: t + .milliseconds(280)) == nil)

    // Backgrounded again before any frame: only the latest return is timed.
    clock.didEnterBackground()
    clock.willEnterForeground(at: t)
    clock.didEnterBackground()
    clock.willEnterForeground(at: t + .seconds(5))
    #expect(clock.frameArrived(at: t + .seconds(6)) == .seconds(1))
}
