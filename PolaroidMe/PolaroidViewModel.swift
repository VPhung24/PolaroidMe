//
//  PolaroidViewModel.swift
//  PolaroidMe
//
//  Created by Vivian Phung on 9/17/25.
//

import SwiftUI
import PhotosUI
import Observation

@Observable
@MainActor
final class PolaroidViewModel {
    var selectedImage: UIImage?
    var transformedImage: UIImage?
    var selectedItem: PhotosPickerItem?
    var isProcessing = false
    var showError = false
    var errorMessage = ""
    var selectedPromptKey = "aged"
    var includeFrame = true

    private let pccService = PCCPolaroidService()

    /// Style briefs sent to Private Cloud Compute. PCC picks film settings for the photo to match;
    /// the frame and caption are drawn on device by `PolaroidRenderer`.
    let polaroidStyles = [
        "aged": "An old, weathered Polaroid that has sat in a shoebox for 40 years: yellowing, color shifts, faded edges, dust spots, subtle light leaks and visible film grain.",
        "vibrant": "A well-preserved Polaroid from the 1980s: slightly faded but still vibrant colors, warm tones, minimal aging, subtle grain and the characteristic Polaroid palette.",
        "dreamy": "A dreamy, romantic Polaroid: rich saturated colors with soft golden-hour warmth, a gentle rainbow light leak, a soft vignette and a touch of grain. Vibrant, not washed out, with warm pink and amber tones."
    ]

    var selectedStyle: String {
        polaroidStyles[selectedPromptKey] ?? polaroidStyles["aged"]!
    }

    func loadSelectedPhoto() async {
        guard let selectedItem = selectedItem else { return }

        do {
            if let data = try await selectedItem.loadTransferable(type: Data.self),
               let uiImage = UIImage(data: data) {
                selectedImage = uiImage
                transformedImage = nil
            }
        } catch {
            errorMessage = "Failed to load image"
            showError = true
        }
    }

    func transformImage() async {
        guard let image = selectedImage else { return }

        isProcessing = true

        do {
            transformedImage = try await pccService.transformImage(
                image,
                style: selectedStyle,
                includeFrame: includeFrame
            )
            isProcessing = false
        } catch {
            isProcessing = false
            errorMessage = error.localizedDescription
            showError = true
        }
    }

    func saveToPhotos() {
        guard let image = transformedImage else { return }
        UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
    }
}
