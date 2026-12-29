import AVFoundation
import CoreMotion
import os
import Vision

/// Samples video frames at ~5 Hz with one analysis in flight; everything else is skipped (TRD §5).
/// `consider` runs on the frames queue; Vision runs on its own queue so capture callbacks never wait.
final class Analyzer: @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.travischeung.photocoach.analysis", qos: .userInitiated)
    private let motion = CMMotionManager()
    private let thresholds: Recipe.Thresholds?
    private let report: @Sendable (FrameReading) -> Void
    private let lock = OSAllocatedUnfairLock(initialState: false) // analysis in flight
    private var lastStart = -Double.infinity // frames queue only

    static func now() -> Double { CMClockGetTime(CMClockGetHostTimeClock()).seconds }

    init(thresholds: Recipe.Thresholds?, report: @escaping @Sendable (FrameReading) -> Void) {
        self.thresholds = thresholds
        self.report = report
        motion.deviceMotionUpdateInterval = 1.0 / 30
        if motion.isDeviceMotionAvailable { motion.startDeviceMotionUpdates() }
    }

    func consider(_ sampleBuffer: CMSampleBuffer) {
        guard let thresholds else { return }
        // Degrade before the camera does (TRD §10).
        let interval: Double
        switch ProcessInfo.processInfo.thermalState {
        case .critical: return
        case .serious: interval = 0.5
        default: interval = 0.2
        }
        let time = CMSampleBufferGetPresentationTimeStamp(sampleBuffer).seconds
        guard time - lastStart >= interval, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer),
              lock.withLock({ busy in busy ? false : { busy = true; return true }() })
        else { return }
        lastStart = time
        let gravity = motion.deviceMotion?.gravity
        let roll = gravity.flatMap { Geometry.roll(gravityX: $0.x, gravityY: $0.y) }
        let pitch = gravity.map { Geometry.pitch(gravityZ: $0.z) }
        nonisolated(unsafe) let pixels = buffer
        queue.async { [self] in
            defer { lock.withLock { $0 = false } }
            let started = ContinuousClock.now
            // Back camera in portrait: the sensor buffer is landscape, upright after `.right`.
            let handler = VNImageRequestHandler(cvPixelBuffer: pixels, orientation: .right)
            let found: (people: [CGRect], ankles: [CGPoint])
            do {
                found = try Self.detect(handler, thresholds: thresholds)
            } catch {
                Metrics.log.error("analysis failed: \(error)")
                return
            }
            report(FrameReading(time: time, people: found.people, ankles: found.ankles, roll: roll, pitch: pitch,
                               analysisMs: started.duration(to: .now).ms))
        }
    }

    static func detect(_ handler: VNImageRequestHandler,
                       thresholds: Recipe.Thresholds) throws -> (people: [CGRect], ankles: [CGPoint]) {
        let rectangles = VNDetectHumanRectanglesRequest()
        rectangles.upperBodyOnly = false
        let pose = VNDetectHumanBodyPoseRequest()
        try handler.perform([rectangles, pose])
        let people = (rectangles.results ?? [])
            .filter { Double($0.confidence) >= thresholds.personConfidence }
            .map { Geometry.photoRect(fromVision: $0.boundingBox) }
        let ankles = (pose.results ?? []).flatMap { body in
            [VNHumanBodyPoseObservation.JointName.leftAnkle, .rightAnkle].compactMap { joint -> CGPoint? in
                guard let point = try? body.recognizedPoint(joint),
                      Double(point.confidence) >= thresholds.ankleConfidence else { return nil }
                return Geometry.photoPoint(fromVision: point.location)
            }
        }
        return (people, ankles)
    }
}
