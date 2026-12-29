import UIKit
import Vision

/// Framing read from a photo the user likes. Stays on the phone.
struct Inspiration: Codable, Sendable {
    let height, x: Double
    let ankleY: Double?
    var thumbnail = Data()

    /// Nil unless there is exactly one clear person.
    init?(reading: FrameReading, backgroundHeightRatio: Double) {
        let subjects = reading.subjects(backgroundHeightRatio: backgroundHeightRatio)
        guard subjects.count == 1, let subject = subjects.first else { return nil }
        height = subject.height
        x = subject.midX
        ankleY = reading.value(for: .footMargin, subject: subject)
    }

    // shortcut: fractions are of the image as given, so screenshots with app chrome or non-3:4 images skew the target; add a crop step if that bites.
    static func read(_ data: Data, thresholds: Recipe.Thresholds) async -> Inspiration? {
        await Task.detached {
            // `data:` honours the image's EXIF orientation.
            guard let found = try? Analyzer.detect(VNImageRequestHandler(data: data), thresholds: thresholds),
                  var result = Inspiration(reading: FrameReading(time: 0, people: found.people, ankles: found.ankles),
                                           backgroundHeightRatio: thresholds.backgroundHeightRatio),
                  let small = UIImage(data: data)?.preparingThumbnail(of: CGSize(width: 360, height: 480))?
                      .jpegData(compressionQuality: 0.8)
            else { return nil }
            result.thumbnail = small
            return result
        }.value
    }
}
