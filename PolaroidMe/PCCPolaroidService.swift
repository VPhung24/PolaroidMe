//
//  PCCPolaroidService.swift
//  PolaroidMe
//

import Foundation
import UIKit
import FoundationModels

/// Uses Apple's Private Cloud Compute model to look at a photo and choose its instant-film look.
/// PCC returns a `PolaroidRecipe` (structured data, not pixels); `PolaroidRenderer` renders it on device.
final class PCCPolaroidService {
    private let model = PrivateCloudComputeLanguageModel()

    enum ServiceError: Error, LocalizedError {
        case imageProcessingError
        case deviceNotEligible
        case systemNotReady
        case quotaLimitReached(resetDate: Date?)
        case networkFailure
        case serviceUnavailable
        case generationError(String)
        case renderingError

        var errorDescription: String? {
            switch self {
            case .imageProcessingError:
                return "Failed to process the image."
            case .deviceNotEligible:
                return "This device can't use Apple Private Cloud Compute."
            case .systemNotReady:
                return "Apple Intelligence isn't ready yet. Make sure it's turned on in Settings, then try again."
            case .quotaLimitReached(let resetDate):
                if let resetDate {
                    let time = resetDate.formatted(date: .omitted, time: .shortened)
                    return "You've reached the Private Cloud Compute limit. Try again after \(time)."
                }
                return "You've reached the Private Cloud Compute limit. Try again later."
            case .networkFailure:
                return "Couldn't reach Private Cloud Compute. Check your connection and try again."
            case .serviceUnavailable:
                return "Private Cloud Compute is temporarily unavailable. Try again shortly."
            case .generationError(let message):
                return "Generation failed: \(message)"
            case .renderingError:
                return "Failed to render the Polaroid."
            }
        }
    }

    func checkAvailability() throws {
        switch model.availability {
        case .available:
            return
        case .unavailable(.deviceNotEligible):
            throw ServiceError.deviceNotEligible
        case .unavailable(.systemNotReady):
            throw ServiceError.systemNotReady
        case .unavailable:
            throw ServiceError.systemNotReady
        }
    }

    func transformImage(_ image: UIImage, style: String, includeFrame: Bool) async throws -> UIImage {
        try checkAvailability()

        let processedImage = ImageProcessor.orientationFixed(image)
        guard let resizedImage = ImageProcessor.resizeImage(processedImage, maxDimension: 1024),
              let cgImage = resizedImage.cgImage else {
            throw ServiceError.imageProcessingError
        }

        let recipe = try await recipe(for: cgImage, style: style)

        guard let rendered = PolaroidRenderer.render(resizedImage, recipe: recipe, includeFrame: includeFrame) else {
            throw ServiceError.renderingError
        }
        return rendered
    }

    private func recipe(for cgImage: CGImage, style: String) async throws -> PolaroidRecipe {
        // A fresh session per photo: each request is independent and shouldn't carry earlier photos in context.
        let session = LanguageModelSession(
            model: model,
            instructions: """
            You are a film photography darkroom expert. You look at a photo and choose settings \
            that make it look like a real instant-film (Polaroid-style) print in the requested style. \
            Tune the settings to this specific photo: its lighting, colors and subject.
            """
        )

        do {
            let response = try await session.respond(generating: PolaroidRecipe.self) {
                Attachment(cgImage, orientation: .up).label("photo")
                "Choose the instant-film settings for this photo. Requested style: \(style)"
            }
            return response.content
        } catch let error as PrivateCloudComputeLanguageModel.Error {
            switch error {
            case .quotaLimitReached(let details):
                throw ServiceError.quotaLimitReached(resetDate: details.resetDate)
            case .networkFailure:
                throw ServiceError.networkFailure
            case .serviceUnavailable:
                throw ServiceError.serviceUnavailable
            @unknown default:
                throw ServiceError.generationError(error.localizedDescription)
            }
        } catch {
            throw ServiceError.generationError(error.localizedDescription)
        }
    }
}
