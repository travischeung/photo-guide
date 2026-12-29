import Photos
import UIKit

@MainActor @Observable
final class CameraModel {
    struct CapturedPhoto {
        let data: Data
        let image: UIImage
    }
    enum SaveState { case idle, saving, failed, denied }

    let service = CameraService()
    let recipe: Recipe?
    /// Nil when the recipe fails to load: the camera still works, without coaching.
    private(set) var coach: Coach?
    private(set) var reading: FrameReading?
    private var expiry: Task<Void, Never>?
    private(set) var inspiration: Inspiration?
    private(set) var inspirationFailed = false
    private static let inspirationKey = "inspiration"
    private(set) var status: CameraService.Status?
    private(set) var frameStats = (delivered: 0, dropped: 0)
    private(set) var isCapturing = false
    private(set) var captureFailed = false
    private(set) var savedConfirmation = false
    /// Held until saved or discarded, so a failed save never loses the photo (PRD F10).
    private(set) var photo: CapturedPhoto?
    private(set) var saveState = SaveState.idle

    init() {
        do {
            let recipe = try Recipe.bundled()
            self.recipe = recipe
            inspiration = UserDefaults.standard.data(forKey: Self.inspirationKey)
                .flatMap { try? JSONDecoder().decode(Inspiration.self, from: $0) }
            coach = Coach(recipe: inspiration.map(recipe.matching) ?? recipe)
        } catch {
            Metrics.log.error("recipe failed to load: \(error)")
            recipe = nil
        }
    }

    func run() async {
        await service.start()
        for await event in service.events {
            switch event {
            case .status(let status):
                self.status = status
                if status != .running { resetCoach() }
            case .observation(let observation): coach(on: observation)
            case .frameStats(let delivered, let dropped): frameStats = (delivered, dropped)
            }
        }
    }

    private func coach(on observation: FrameReading) {
        guard photo == nil, status == .running else { return }
        reading = observation
        updateCoach { $0.update(observation, now: Analyzer.now()) }
        // Advice expires if analysis stops arriving.
        expiry?.cancel()
        expiry = Task {
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled { resetCoach() }
        }
    }

    func useInspiration(_ data: Data?) async {
        inspirationFailed = false
        guard let recipe else { return }
        guard let data, let new = await Inspiration.read(data, thresholds: recipe.thresholds) else {
            inspirationFailed = true
            return
        }
        apply(new)
    }

    func apply(_ new: Inspiration?) {
        guard let recipe else { return }
        inspiration = new
        inspirationFailed = false
        UserDefaults.standard.set(new.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.inspirationKey)
        coach = Coach(recipe: new.map(recipe.matching) ?? recipe)
        resetCoach() // frames already in flight belong to the old target
    }

    func skipSuggestion() { updateCoach { $0.skip(now: Analyzer.now()) } }
    func togglePause() { updateCoach { $0.togglePause(now: Analyzer.now()) } }
    private func resetCoach() { updateCoach { $0.reset(now: Analyzer.now()) } }

    private func updateCoach(_ change: (inout Coach) -> Void) {
        guard var next = coach else { return }
        let before = next.display
        change(&next)
        coach = next
        if next.display != before { Metrics.log.notice("coach: \(String(describing: next.display))") }
    }

    func capture() async {
        guard !isCapturing, photo == nil else { return }
        let tap = ContinuousClock.now
        Metrics.signposter.emitEvent("ShutterTap")
        isCapturing = true
        captureFailed = false
        defer { isCapturing = false }
        do {
            let data = try await service.capturePhoto(tappedAt: tap)
            guard let image = await UIImage(data: data)?.byPreparingForDisplay() else {
                throw CameraService.CameraError.noPhotoData
            }
            photo = CapturedPhoto(data: data, image: image)
            resetCoach()
        } catch {
            Metrics.log.error("capture failed: \(error)")
            captureFailed = true
        }
    }

    func save() async {
        guard let data = photo?.data, saveState != .saving else { return }
        saveState = .saving
        guard await PHPhotoLibrary.requestAuthorization(for: .addOnly) == .authorized else {
            saveState = .denied
            return
        }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
            }
            photo = nil
            saveState = .idle
            savedConfirmation = true
        } catch {
            Metrics.log.error("save failed: \(error)")
            saveState = .failed
        }
    }

    func discard() {
        photo = nil
        saveState = .idle
    }

    func clearConfirmation() {
        savedConfirmation = false
    }
}
