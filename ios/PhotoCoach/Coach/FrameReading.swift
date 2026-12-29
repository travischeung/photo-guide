import CoreGraphics

/// One analysed frame, in photo coordinates: 0...1 of the captured portrait photo,
/// origin top-left, x to the photographer's right (TRD §6).
struct FrameReading: Sendable {
    var time: Double
    var people: [CGRect] = []
    var ankles: [CGPoint] = []
    /// Degrees, positive clockwise. Nil when the phone is too flat to tell.
    var roll: Double?
    /// Degrees; negative when the camera points down.
    var pitch: Double?
    var analysisMs = 0

    /// Much smaller people are treated as background.
    func subjects(backgroundHeightRatio: Double) -> [CGRect] {
        let tallest = people.map(\.height).max() ?? 0
        return people.filter { $0.height >= tallest * backgroundHeightRatio }
    }

    func value(for check: Recipe.Check.ID, subject: CGRect) -> Double? {
        switch check {
        case .size: subject.height
        case .horizontal: subject.midX
        // Lowest ankle belonging to the subject. Missing ankles are unknown, never cropping.
        case .footMargin: ankles.filter { $0.x >= subject.minX && $0.x <= subject.maxX }.map(\.y).max().map(Double.init)
        case .roll: roll
        case .pitch: pitch
        }
    }
}

enum Geometry {
    /// Vision's normalised, bottom-left-origin coordinates on an already-upright image to photo coordinates.
    /// No crop step: the preview is letterboxed and analysis frames share the photo's 4:3 field of view.
    static func photoRect(fromVision r: CGRect) -> CGRect {
        CGRect(x: r.minX, y: 1 - r.maxY, width: r.width, height: r.height)
    }

    static func photoPoint(fromVision p: CGPoint) -> CGPoint {
        CGPoint(x: p.x, y: 1 - p.y)
    }

    /// Gravity's z axis points out of the screen: negative when the back camera looks down.
    static func pitch(gravityZ z: Double) -> Double {
        asin(max(-1, min(1, z))) * 180 / .pi
    }

    /// Gravity in device axes (x right, y up the screen) to roll in a portrait hold.
    static func roll(gravityX x: Double, gravityY y: Double) -> Double? {
        guard (x * x + y * y).squareRoot() > 0.5 else { return nil }
        return atan2(x, -y) * 180 / .pi
    }
}
