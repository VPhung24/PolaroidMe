//
//  PolaroidRecipe.swift
//  PolaroidMe
//

import FoundationModels

/// The film "look" that Private Cloud Compute picks for a photo.
/// PCC sees the photo and fills in these values; `PolaroidRenderer` turns them into pixels on device.
@Generable(description: "Darkroom settings that make one specific photo look like a real instant-film print")
struct PolaroidRecipe {
    @Guide(description: "Shift in white balance in Kelvin. Positive values warm the image (yellow/amber), negative values cool it (blue).", .range(-1500...2500))
    var warmthShift: Double

    @Guide(description: "Shift in green-magenta tint. Positive adds magenta, negative adds green.", .range(-40...40))
    var tintShift: Double

    @Guide(description: "Color saturation multiplier. 1 leaves colors unchanged, below 1 mutes them, above 1 boosts them.", .range(0.4...1.5))
    var saturation: Double

    @Guide(description: "Contrast multiplier. 1 leaves contrast unchanged.", .range(0.7...1.3))
    var contrast: Double

    @Guide(description: "Exposure change in stops.", .range(-0.6...0.6))
    var exposure: Double

    @Guide(description: "How much the blacks are lifted and the print looks washed out, 0 is none and 1 is heavy.", .range(0...1))
    var fade: Double

    @Guide(description: "Amount of film grain, 0 is none and 1 is heavy.", .range(0...1))
    var grain: Double

    @Guide(description: "Strength of dark corners, 0 is none and 1 is strong.", .range(0...1))
    var vignette: Double

    @Guide(description: "Strength of a warm light leak glowing in from one edge, 0 is none and 1 is strong.", .range(0...1))
    var lightLeak: Double

    @Guide(description: "Which edge the light leak comes from.", .anyOf(["top", "bottom", "left", "right"]))
    var lightLeakEdge: String

    @Guide(description: "Amount of age damage such as dust specks and yellowed edges, 0 is a pristine print and 1 is a print kept 40 years in a shoebox.", .range(0...1))
    var wear: Double

    @Guide(description: "A short handwritten-style caption for the bottom border of the print, at most 4 words, lowercase, no quotes or emoji.")
    var caption: String
}
