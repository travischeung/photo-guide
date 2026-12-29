import SwiftUI

/// One line of guidance above the photo area. It never covers or disables the shutter (F06).
struct CoachingBar: View {
    let model: CameraModel
    let display: Coach.Display
    let showIntro: () -> Void

    private var message: String {
        switch display {
        case .observing: "Checking the framing…"
        case .adjusting(_, let text): text
        case .ready: "Framing looks good"
        case .uncertain(let text): text
        case .paused: "Coaching paused"
        }
    }

    private var isReady: Bool { display == .ready }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                // Readiness is shown by icon and words, not colour alone.
                if isReady { Image(systemName: "checkmark.circle.fill").accessibilityHidden(true) }
                Text(message).multilineTextAlignment(.center)
            }
            .font(.title3.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.black.opacity(0.65), in: .rect(cornerRadius: 16))

            HStack(spacing: 20) {
                Button("Tips", systemImage: "info.circle", action: showIntro)
                if case .adjusting = display {
                    Button("Skip", systemImage: "forward.end") { model.skipSuggestion() }
                }
                Button(display == .paused ? "Resume" : "Pause",
                       systemImage: display == .paused ? "play" : "pause") { model.togglePause() }
            }
            .font(.subheadline)
            .buttonStyle(.bordered)
            .tint(.white)
        }
        .padding(.horizontal, 16)
        .sensoryFeedback(.success, trigger: isReady) { _, ready in ready }
        .onChange(of: message) {
            if display != .observing { AccessibilityNotification.Announcement(message).post() }
        }
    }
}

struct RecipeIntro: View {
    let recipe: Recipe
    let start: () -> Void

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                Text(recipe.title).font(.title.bold())
                Text(recipe.goal)
                ForEach(recipe.startingInstructions, id: \.self) { Label($0, systemImage: "figure.stand") }
                Button("Start", action: start)
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: .infinity)
            }
            .foregroundStyle(.white)
            .padding(28)
        }
        .accessibilityAddTraits(.isModal)
    }
}
