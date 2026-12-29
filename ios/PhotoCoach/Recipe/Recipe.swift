import Foundation

/// TRD §7. Every number the coach uses lives in the bundled JSON, so tuning needs no code change.
struct Recipe: Decodable, Sendable {
    struct Check: Decodable, Sendable {
        /// Unknown ids fail decoding.
        enum ID: String, Decodable, Sendable { case size, footMargin, horizontal, roll }
        let id: ID
        /// Must be measurable before the shot can be called ready.
        let required: Bool
        let min: Double
        let max: Double
        /// Once failing, the value must come this far inside the range to pass.
        let hysteresis: Double
        let below: String?
        let above: String?
    }
    struct Thresholds: Decodable, Sendable {
        let personConfidence, ankleConfidence, backgroundHeightRatio, subjectJump: Double
    }
    struct Temporal: Decodable, Sendable {
        let evidenceDwell, minInstruction, readyDwell, skipCooldown, lostGrace, uncertainAfter, maxAge: Double
    }
    enum Invalid: Error { case noChecks, duplicateCheck, range(Check.ID), missingAction(Check.ID), missingFile }

    let id: String
    let version: Int
    let title: String
    let goal: String
    let applicability: String
    let provenance: String
    let startingInstructions: [String]
    let thresholds: Thresholds
    let temporal: Temporal
    /// In priority order: inclusion, then framing, then orientation (PRD §7).
    let checks: [Check]

    static func decode(_ data: Data) throws -> Recipe {
        let recipe = try JSONDecoder().decode(Recipe.self, from: data)
        guard !recipe.checks.isEmpty else { throw Invalid.noChecks }
        guard Set(recipe.checks.map(\.id)).count == recipe.checks.count else { throw Invalid.duplicateCheck }
        for check in recipe.checks {
            guard check.min < check.max, check.hysteresis >= 0, check.hysteresis * 2 < check.max - check.min else {
                throw Invalid.range(check.id)
            }
            guard check.below != nil || check.above != nil else { throw Invalid.missingAction(check.id) }
        }
        return recipe
    }

    static func bundled() throws -> Recipe {
        guard let url = Bundle.main.url(forResource: "full-body-outfit", withExtension: "json") else {
            throw Invalid.missingFile
        }
        return try decode(Data(contentsOf: url))
    }
}
