import os

/// Phase 1 baseline instrumentation (TRD §9). Read in Console/Xcode logs (category "metrics")
/// or as Points of Interest in Instruments.
enum Metrics {
    static let launch = ContinuousClock.now
    static let log = Logger(subsystem: "com.travischeung.photocoach", category: "metrics")
    static let signposter = OSSignposter(subsystem: "com.travischeung.photocoach", category: .pointsOfInterest)
}

/// Times each return from background to the next camera frame, once.
/// Control Center and call banners don't background the app, so they never arm it.
struct WarmStartClock {
    private var wasBackgrounded = false
    private var start: ContinuousClock.Instant?

    mutating func didEnterBackground() {
        wasBackgrounded = true
        start = nil
    }

    mutating func willEnterForeground(at now: ContinuousClock.Instant) {
        guard wasBackgrounded else { return } // never on cold launch
        wasBackgrounded = false
        start = now
    }

    mutating func frameArrived(at now: ContinuousClock.Instant) -> Duration? {
        defer { start = nil }
        return start?.duration(to: now)
    }
}

extension Duration {
    var ms: Int { Int(self / .milliseconds(1)) }
}
