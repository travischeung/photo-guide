import CoreGraphics

/// TRD §8 state machine and temporal policy. Pure: time comes in with each call.
struct Coach: Sendable {
    enum Display: Equatable, Sendable {
        case observing
        case adjusting(Recipe.Check.ID, String)
        case ready
        case uncertain(String)
        case paused
    }
    private enum Side { case below, above }
    private struct Evidence {
        var side: Side
        var since: Double
        var lastSeen: Double
    }

    let recipe: Recipe
    private(set) var display = Display.observing

    private var evidence: [Recipe.Check.ID: Evidence] = [:]
    private var skippedUntil: [Recipe.Check.ID: Double] = [:]
    private var shownAt = 0.0
    private var readySince: Double?
    private var lostSince: Double?
    private var lastCenter: CGPoint?
    private var lastTime = -Double.infinity

    init(recipe: Recipe) { self.recipe = recipe }

    mutating func update(_ observation: FrameReading, now: Double) {
        let timing = recipe.temporal
        let t = observation.time
        // Out-of-order, pre-reset and expired results are ignored.
        guard display != .paused, t > lastTime, now - t <= timing.maxAge else { return }
        lastTime = t

        let subjects = observation.subjects(backgroundHeightRatio: recipe.thresholds.backgroundHeightRatio)
        guard subjects.count == 1, let subject = subjects.first else {
            let since = lostSince ?? t
            lostSince = since
            if t - since >= timing.uncertainAfter {
                clearEvidence()
                display = .uncertain(subjects.isEmpty ? "I can't see anyone yet." : "Frame just one person.")
            } else if t - since >= timing.lostGrace {
                clearEvidence()
                display = .observing
            }
            return
        }
        lostSince = nil

        let center = CGPoint(x: subject.midX, y: subject.midY)
        if let last = lastCenter, hypot(center.x - last.x, center.y - last.y) > recipe.thresholds.subjectJump {
            clearEvidence()
            display = .observing
        }
        lastCenter = center

        var allRequiredKnown = true
        for check in recipe.checks {
            guard let value = observation.value(for: check.id, subject: subject) else {
                if check.required { allRequiredKnown = false }
                if let old = evidence[check.id], t - old.lastSeen > timing.lostGrace { evidence[check.id] = nil }
                continue
            }
            let old = evidence[check.id]
            let low = check.min + (old?.side == .below ? check.hysteresis : 0)
            let high = check.max - (old?.side == .above ? check.hysteresis : 0)
            let side: Side? = value < low && check.below != nil ? .below
                : value > high && check.above != nil ? .above : nil
            if let side {
                evidence[check.id] = Evidence(side: side, since: old?.side == side ? old!.since : t, lastSeen: t)
            } else {
                evidence[check.id] = nil
            }
        }

        let candidates = recipe.checks.filter { check in
            guard let e = evidence[check.id], t - e.since >= timing.evidenceDwell else { return false }
            return t >= skippedUntil[check.id, default: 0]
        }

        // Keep the current instruction while it stays true; a higher priority one waits its turn.
        if case .adjusting(let id, let text) = display, let e = evidence[id], text == action(id, e.side) {
            if let first = candidates.first, first.id != id, t - shownAt >= timing.minInstruction,
               priority(first.id) < priority(id) {
                show(first.id, at: t)
            }
            return
        }
        if let first = candidates.first {
            show(first.id, at: t)
            return
        }

        // Ready holds until a problem lasts long enough to become an instruction.
        let dwelled = evidence.values.contains { t - $0.since >= timing.evidenceDwell }
        if display == .ready, !dwelled, allRequiredKnown { return }
        guard evidence.isEmpty, allRequiredKnown else {
            readySince = nil
            display = .observing
            return
        }
        let since = readySince ?? t
        readySince = since
        display = t - since >= timing.readyDwell ? .ready : .observing
    }

    mutating func skip(now: Double) {
        guard case .adjusting(let id, _) = display else { return }
        skippedUntil[id] = now + recipe.temporal.skipCooldown
        display = .observing
    }

    mutating func togglePause(now: Double) {
        let pause = display != .paused
        reset(now: now)
        display = pause ? .paused : .observing
    }

    /// Interruption, review or stalled analysis: forget everything, including frames already in flight.
    mutating func reset(now: Double) {
        clearEvidence()
        lostSince = nil
        lastCenter = nil
        lastTime = now
        if display != .paused { display = .observing }
    }

    private mutating func clearEvidence() {
        evidence = [:]
        readySince = nil
    }

    private mutating func show(_ id: Recipe.Check.ID, at time: Double) {
        guard let side = evidence[id]?.side, let text = action(id, side) else { return }
        display = .adjusting(id, text)
        shownAt = time
        readySince = nil
    }

    private func action(_ id: Recipe.Check.ID, _ side: Side) -> String? {
        let check = recipe.checks.first { $0.id == id }
        return side == .below ? check?.below : check?.above
    }

    private func priority(_ id: Recipe.Check.ID) -> Int {
        recipe.checks.firstIndex { $0.id == id } ?? .max
    }
}
