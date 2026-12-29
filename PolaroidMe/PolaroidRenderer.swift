//
//  PolaroidRenderer.swift
//  PolaroidMe
//

import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins

/// Renders a `PolaroidRecipe` onto a photo, entirely on device.
enum PolaroidRenderer {
    private static let context = CIContext(options: [.cacheIntermediates: false])

    static func render(_ image: UIImage, recipe: PolaroidRecipe, includeFrame: Bool) -> UIImage? {
        guard let filtered = applyFilm(to: image, recipe: recipe) else { return nil }
        let aged = applyWear(to: filtered, amount: clamp(recipe.wear))
        return includeFrame ? addFrame(to: aged, caption: recipe.caption, wear: clamp(recipe.wear)) : aged
    }

    // MARK: - Film look (Core Image)

    private static func applyFilm(to image: UIImage, recipe: PolaroidRecipe) -> UIImage? {
        guard let cgImage = image.cgImage else { return nil }
        let input = CIImage(cgImage: cgImage)
        let extent = input.extent
        var output = input

        // White balance: a higher neutral than the target warms the image, like a temperature slider.
        let temperature = CIFilter.temperatureAndTint()
        temperature.inputImage = output
        temperature.neutral = CIVector(x: 6500 + recipe.warmthShift, y: recipe.tintShift)
        temperature.targetNeutral = CIVector(x: 6500, y: 0)
        output = temperature.outputImage ?? output

        let exposure = CIFilter.exposureAdjust()
        exposure.inputImage = output
        exposure.ev = Float(recipe.exposure)
        output = exposure.outputImage ?? output

        let colorControls = CIFilter.colorControls()
        colorControls.inputImage = output
        colorControls.saturation = Float(recipe.saturation)
        colorControls.contrast = Float(recipe.contrast)
        output = colorControls.outputImage ?? output

        // Fade: lift the blacks and pull down the whites, like an instant print.
        let fade = CGFloat(clamp(recipe.fade))
        if fade > 0 {
            let scale = 1 - fade * 0.28
            let lift = fade * 0.14
            let matrix = CIFilter.colorMatrix()
            matrix.inputImage = output
            matrix.rVector = CIVector(x: scale, y: 0, z: 0, w: 0)
            matrix.gVector = CIVector(x: 0, y: scale, z: 0, w: 0)
            matrix.bVector = CIVector(x: 0, y: 0, z: scale, w: 0)
            matrix.biasVector = CIVector(x: lift, y: lift, z: lift * 0.9, w: 0)
            output = matrix.outputImage ?? output
        }

        // Light leak: a warm glow screened in from one edge.
        let leak = CGFloat(clamp(recipe.lightLeak))
        if leak > 0 {
            let center: CGPoint
            switch recipe.lightLeakEdge {
            case "top": center = CGPoint(x: extent.midX, y: extent.maxY + extent.height * 0.05)
            case "bottom": center = CGPoint(x: extent.midX, y: extent.minY - extent.height * 0.05)
            case "left": center = CGPoint(x: extent.minX - extent.width * 0.05, y: extent.midY)
            default: center = CGPoint(x: extent.maxX + extent.width * 0.05, y: extent.midY)
            }
            let gradient = CIFilter.radialGradient()
            gradient.center = center
            gradient.radius0 = 0
            gradient.radius1 = Float(max(extent.width, extent.height) * 0.55)
            gradient.color0 = CIColor(red: 1.0, green: 0.45, blue: 0.15, alpha: 0.85 * leak)
            gradient.color1 = CIColor(red: 1.0, green: 0.3, blue: 0.4, alpha: 0)
            if let glow = gradient.outputImage?.cropped(to: extent) {
                let screen = CIFilter.screenBlendMode()
                screen.inputImage = glow
                screen.backgroundImage = output
                output = screen.outputImage ?? output
            }
        }

        let vignetteAmount = clamp(recipe.vignette)
        if vignetteAmount > 0 {
            let vignette = CIFilter.vignetteEffect()
            vignette.inputImage = output
            vignette.center = CGPoint(x: extent.midX, y: extent.midY)
            vignette.radius = Float(max(extent.width, extent.height) * 0.75)
            vignette.intensity = Float(vignetteAmount * 0.9)
            vignette.falloff = 0.6
            output = vignette.outputImage ?? output
        }

        // Grain: grey noise around mid-grey, soft-light blended so mid-grey leaves the image unchanged.
        let grain = CGFloat(clamp(recipe.grain))
        if grain > 0, let noise = CIFilter.randomGenerator().outputImage {
            let strength = grain * 0.12
            let mono = CIFilter.colorMatrix()
            mono.inputImage = noise
            mono.rVector = CIVector(x: strength, y: 0, z: 0, w: 0)
            mono.gVector = CIVector(x: strength, y: 0, z: 0, w: 0)
            mono.bVector = CIVector(x: strength, y: 0, z: 0, w: 0)
            mono.aVector = CIVector(x: 0, y: 0, z: 0, w: 0)
            mono.biasVector = CIVector(x: 0.5 - strength / 2, y: 0.5 - strength / 2, z: 0.5 - strength / 2, w: 1)
            if let grainImage = mono.outputImage?.cropped(to: extent) {
                let softLight = CIFilter.softLightBlendMode()
                softLight.inputImage = grainImage
                softLight.backgroundImage = output
                output = softLight.outputImage ?? output
            }
        }

        guard let rendered = context.createCGImage(output.cropped(to: extent), from: extent) else { return nil }
        return UIImage(cgImage: rendered, scale: image.scale, orientation: .up)
    }

    // MARK: - Age (Core Graphics)

    /// Yellowed edges and dust specks. Seeded from the image size so a photo renders the same each time.
    private static func applyWear(to image: UIImage, amount: Double) -> UIImage {
        guard amount > 0.05 else { return image }
        let size = image.size
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale

        return UIGraphicsImageRenderer(size: size, format: format).image { rendererContext in
            let cg = rendererContext.cgContext
            image.draw(at: .zero)

            // Yellowing that creeps in from the edges.
            let colorSpace = CGColorSpaceCreateDeviceRGB()
            let edgeColor = UIColor(red: 0.85, green: 0.7, blue: 0.35, alpha: 0.45 * amount).cgColor
            let clear = UIColor(red: 0.85, green: 0.7, blue: 0.35, alpha: 0).cgColor
            if let gradient = CGGradient(colorsSpace: colorSpace, colors: [clear, edgeColor] as CFArray, locations: [0.55, 1]) {
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let radius = hypot(size.width, size.height) / 2
                cg.saveGState()
                cg.setBlendMode(.multiply)
                cg.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
                cg.restoreGState()
            }

            // Dust specks and tiny scratches.
            var generator = SeededGenerator(seed: UInt64(size.width * 7919 + size.height))
            let speckCount = Int(amount * 90)
            for _ in 0..<speckCount {
                let point = CGPoint(x: .random(in: 0..<size.width, using: &generator),
                                    y: .random(in: 0..<size.height, using: &generator))
                let radius = CGFloat.random(in: 0.4...1.8, using: &generator) * max(size.width, size.height) / 1024
                let light = Bool.random(using: &generator)
                let color = light ? UIColor(white: 1, alpha: 0.55) : UIColor(white: 0.1, alpha: 0.45)
                cg.setFillColor(color.cgColor)
                cg.fillEllipse(in: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2))
            }
        }
    }

    // MARK: - Frame

    private static func addFrame(to image: UIImage, caption: String, wear: Double) -> UIImage {
        let photoSize = image.size
        let side = photoSize.width * 0.06
        let bottom = photoSize.width * 0.24
        let canvas = CGSize(width: photoSize.width + side * 2, height: photoSize.height + side + bottom)
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale

        // Older prints get a creamier, more yellowed border.
        let paper = UIColor(red: 0.98 - 0.04 * wear, green: 0.97 - 0.07 * wear, blue: 0.94 - 0.16 * wear, alpha: 1)

        return UIGraphicsImageRenderer(size: canvas, format: format).image { rendererContext in
            paper.setFill()
            rendererContext.fill(CGRect(origin: .zero, size: canvas))

            image.draw(in: CGRect(x: side, y: side, width: photoSize.width, height: photoSize.height))

            // Hairline inner shadow where the photo meets the border.
            UIColor(white: 0, alpha: 0.12).setStroke()
            let edge = UIBezierPath(rect: CGRect(x: side, y: side, width: photoSize.width, height: photoSize.height))
            edge.lineWidth = max(1, photoSize.width / 1024)
            edge.stroke()

            let text = caption.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return }
            let fontSize = bottom * 0.28
            let font = UIFont(name: "Noteworthy-Bold", size: fontSize) ?? UIFont.systemFont(ofSize: fontSize)
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            paragraph.lineBreakMode = .byTruncatingTail
            let attributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: UIColor(red: 0.15, green: 0.17, blue: 0.3, alpha: 0.85),
                .paragraphStyle: paragraph,
            ]
            let textHeight = font.lineHeight
            let textRect = CGRect(x: side,
                                  y: side + photoSize.height + (bottom - textHeight) / 2,
                                  width: photoSize.width,
                                  height: textHeight)
            (text as NSString).draw(in: textRect, withAttributes: attributes)
        }
    }

    private static func clamp(_ value: Double) -> Double { min(max(value, 0), 1) }
}

/// Small deterministic RNG (SplitMix64) so wear marks don't change between renders of the same photo.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
