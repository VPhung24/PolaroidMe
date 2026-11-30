//
//  PolaroidMeTests.swift
//  PolaroidMeTests
//
//  Created by Vivian Phung on 9/17/25.
//

import Testing
import UIKit
import FoundationModels
@testable import PolaroidMe

struct PolaroidRendererTests {

    /// A synthetic photo: a horizontal grey ramp with a colored block, so the color math has something to act on.
    private func samplePhoto(size: CGSize = CGSize(width: 800, height: 600)) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            for x in stride(from: 0, to: Int(size.width), by: 4) {
                UIColor(white: CGFloat(x) / size.width, alpha: 1).setFill()
                context.fill(CGRect(x: CGFloat(x), y: 0, width: 4, height: size.height))
            }
            UIColor(red: 0.2, green: 0.6, blue: 0.8, alpha: 1).setFill()
            context.fill(CGRect(x: size.width * 0.3, y: size.height * 0.3, width: size.width * 0.4, height: size.height * 0.4))
        }
    }

    private func recipe(warmth: Double) -> PolaroidRecipe {
        PolaroidRecipe(warmthShift: warmth, tintShift: 0, saturation: 1, contrast: 1, exposure: 0,
                       fade: 0, grain: 0, vignette: 0, lightLeak: 0, lightLeakEdge: "right", wear: 0, caption: "")
    }

    /// Mean red minus mean blue across the image.
    private func warmth(of image: UIImage) -> Double {
        let cg = image.cgImage!
        let width = cg.width, height = cg.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let ctx = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        var total = 0.0
        for i in stride(from: 0, to: pixels.count, by: 4) {
            total += Double(pixels[i]) - Double(pixels[i + 2])
        }
        return total / Double(width * height)
    }

    @Test func positiveWarmthShiftWarmsTheImage() throws {
        let photo = samplePhoto()
        let neutral = try #require(PolaroidRenderer.render(photo, recipe: recipe(warmth: 0), includeFrame: false))
        let warm = try #require(PolaroidRenderer.render(photo, recipe: recipe(warmth: 2000), includeFrame: false))
        let cool = try #require(PolaroidRenderer.render(photo, recipe: recipe(warmth: -1500), includeFrame: false))
        #expect(warmth(of: warm) > warmth(of: neutral))
        #expect(warmth(of: cool) < warmth(of: neutral))
    }

    @Test func framedPrintHasPolaroidProportions() throws {
        let photo = samplePhoto()
        let full = PolaroidRecipe(warmthShift: 900, tintShift: 10, saturation: 0.8, contrast: 0.95, exposure: 0.1,
                                  fade: 0.6, grain: 0.6, vignette: 0.5, lightLeak: 0.7, lightLeakEdge: "left",
                                  wear: 0.8, caption: "summer '86")
        let framed = try #require(PolaroidRenderer.render(photo, recipe: full, includeFrame: true))
        let unframed = try #require(PolaroidRenderer.render(photo, recipe: full, includeFrame: false))

        #expect(unframed.size == photo.size)
        #expect(abs(framed.size.width - photo.size.width * 1.12) < 0.5)
        #expect(abs(framed.size.height - (photo.size.height + photo.size.width * 0.30)) < 0.5)

        if let dir = ProcessInfo.processInfo.environment["POLAROID_TEST_OUTPUT"] {
            try framed.pngData()?.write(to: URL(fileURLWithPath: dir).appendingPathComponent("framed.png"))
            try unframed.pngData()?.write(to: URL(fileURLWithPath: dir).appendingPathComponent("unframed.png"))
        }
    }

    @Test func reportPrivateCloudComputeStatus() {
        let model = PrivateCloudComputeLanguageModel()
        print("PCC availability: \(model.availability)")
        print("PCC supports vision: \(model.capabilities.contains(.vision))")
    }
}
