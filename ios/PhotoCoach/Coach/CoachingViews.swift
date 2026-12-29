import PhotosUI
import SwiftUI

/// One line of guidance above the photo area. It never covers or disables the shutter (F06).
struct CoachingBar: View {
    let model: CameraModel
    let display: Coach.Display
    let showIntro: () -> Void
    @State private var picked: PhotosPickerItem?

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

            if model.inspirationFailed {
                Text("Couldn't find one person in that photo.")
                    .font(.subheadline)
                    .foregroundStyle(.white)
            }

            HStack(spacing: 12) {
                // The system picker needs no photo-library permission.
                let pickerTitle = model.inspiration == nil ? "Inspiration" : "Change photo"
                PhotosPicker(selection: $picked, matching: .images) {
                    Label(pickerTitle, systemImage: "photo")
                }
                Button("Tips", systemImage: "info.circle", action: showIntro)
                    .labelStyle(.iconOnly)
                if case .adjusting = display {
                    Button("Skip", systemImage: "forward.end") { model.skipSuggestion() }
                }
                Button(display == .paused ? "Resume" : "Pause",
                       systemImage: display == .paused ? "play" : "pause") { model.togglePause() }
                    .labelStyle(.iconOnly)
            }
            .font(.subheadline)
            .buttonStyle(.bordered)
            .tint(.white)
        }
        .padding(.horizontal, 16)
        .onChange(of: picked) { _, item in
            guard let item else { return }
            picked = nil
            Task { await model.useInspiration(try? await item.loadTransferable(type: Data.self)) }
        }
        .sensoryFeedback(.success, trigger: isReady) { _, ready in ready }
        .onChange(of: message) {
            if display != .observing { AccessibilityNotification.Announcement(message).post() }
        }
    }
}

struct RecipeIntro: View {
    let recipe: Recipe
    let inspiration: Inspiration?
    let clearInspiration: () -> Void
    let start: () -> Void

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                Text(recipe.title).font(.title.bold())
                Text(recipe.goal)
                ForEach(recipe.startingInstructions, id: \.self) { Label($0, systemImage: "figure.stand") }
                if let inspiration, let image = UIImage(data: inspiration.thumbnail) {
                    // Shown here only, never over the viewfinder (D03).
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 180)
                        .accessibilityLabel("Your inspiration photo")
                    Button("Stop matching this photo", action: clearInspiration)
                        .frame(maxWidth: .infinity)
                }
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
