import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation

struct Palette: Equatable {
    let tint: NSColor
    let stroke: NSColor
    let hoverFill: NSColor

    static let fallback = Palette(
        tint: NSColor(calibratedWhite: 0.6, alpha: 1),
        stroke: NSColor(calibratedWhite: 0.25, alpha: 1),
        hoverFill: NSColor(calibratedWhite: 0.2, alpha: 0.6)
    )
}

final class WallpaperColorSampler {
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])
    private var cache: [String: Palette] = [:]
    private let queue = DispatchQueue(label: "WallpaperColorSampler", qos: .userInitiated)

    func palette(for screen: NSScreen) -> Palette {
        cache[cacheKey(for: screen)] ?? .fallback
    }

    /// Sample a palette from an explicit image URL (one the user just dragged onto us).
    /// `completion` is only invoked on success — on failure the existing palette
    /// is left untouched so we don't flash back to gray.
    func refresh(from url: URL, screen: NSScreen, completion: @escaping (Palette) -> Void) {
        let key = cacheKey(for: screen)
        queue.async { [weak self] in
            guard let self, let palette = self.computePalette(from: url) else { return }
            DispatchQueue.main.async {
                self.cache[key] = palette
                completion(palette)
            }
        }
    }

    private func cacheKey(for screen: NSScreen) -> String {
        screen.localizedName
    }

    private func computePalette(from url: URL) -> Palette? {
        guard let image = CIImage(contentsOf: url) else { return nil }
        let extent = image.extent
        guard extent.width > 0, extent.height > 0 else { return nil }

        let filter = CIFilter.areaAverage()
        filter.inputImage = image
        filter.extent = extent
        guard let output = filter.outputImage else { return nil }

        var bitmap = [UInt8](repeating: 0, count: 4)
        ciContext.render(
            output,
            toBitmap: &bitmap,
            rowBytes: 4,
            bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8,
            colorSpace: CGColorSpace(name: CGColorSpace.sRGB)
        )

        let r = CGFloat(bitmap[0]) / 255.0
        let g = CGFloat(bitmap[1]) / 255.0
        let b = CGFloat(bitmap[2]) / 255.0
        let baseColor = NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
        return makePalette(from: baseColor)
    }

    private func makePalette(from base: NSColor) -> Palette {
        let hsb = base.usingColorSpace(.sRGB) ?? base
        var h: CGFloat = 0, s: CGFloat = 0, br: CGFloat = 0, a: CGFloat = 1
        hsb.getHue(&h, saturation: &s, brightness: &br, alpha: &a)

        // Stroke: deeper, more saturated variant.
        let strokeBrightness = max(0.12, br * 0.55)
        let strokeSaturation = min(1.0, s + 0.15)
        let stroke = NSColor(hue: h, saturation: strokeSaturation, brightness: strokeBrightness, alpha: 1)

        // Tint: light fill used as a faint overlay.
        let tint = NSColor(hue: h, saturation: max(0.15, s * 0.6), brightness: min(1.0, br * 1.05), alpha: 1)

        // Hover fill: darker, more opaque to indicate "drop here".
        let hoverFill = NSColor(hue: h, saturation: min(1.0, s + 0.1), brightness: max(0.18, br * 0.45), alpha: 0.6)

        return Palette(tint: tint, stroke: stroke, hoverFill: hoverFill)
    }
}
