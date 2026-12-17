#if canImport(CoreGraphics)
import ColoringCore
import CoreGraphics

/// Renders the page into an sRGB bitmap: thumbnails and tests.
public enum BitmapRenderer {
    public static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

    /// An RGBA8 bitmap of `canvas` points at `scale` pixels per point, with
    /// the top-left origin used on screen.
    public static func image(
        _ scene: RenderScene,
        state: ArtworkState,
        canvas: Size,
        view: ViewState = .reset,
        scale: Double = 1,
        background: RGBColor = .white
    ) -> CGImage? {
        guard let context = makeContext(canvas: canvas, view: view, viewBox: scene.viewBox, scale: scale, background: background) else { return nil }
        ColoringRenderer.draw(scene, state: state, in: context)
        return context.makeImage()
    }

    /// An sRGB bitmap context already transformed to SVG units for `view`.
    public static func makeContext(canvas: Size, view: ViewState, viewBox: Size, scale: Double, background: RGBColor = .white) -> CGContext? {
        let width = Int((canvas.width * scale).rounded()), height = Int((canvas.height * scale).rounded())
        guard width > 0, height > 0,
              let context = CGContext(
                  data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                  space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              )
        else { return nil }
        context.setFillColor(background.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        // Flip to a top-left origin, then scale points to pixels.
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: scale, y: -scale)
        context.concatenate(ColoringRenderer.transform(canvas: canvas, viewBox: viewBox, view: view))
        return context
    }
}

/// Reads pixels back from a rendered image.
public struct PixelReader {
    public let width: Int
    public let height: Int
    private let bytes: [UInt8]

    public init?(_ image: CGImage) {
        width = image.width
        height = image.height
        var buffer = [UInt8](repeating: 0, count: width * height * 4)
        let ok = buffer.withUnsafeMutableBytes { raw -> Bool in
            guard let context = CGContext(
                data: raw.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: image.width * 4, space: BitmapRenderer.colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return true
        }
        guard ok else { return nil }
        bytes = buffer
    }

    /// The pixel at (x, y), top-left origin.
    public func color(x: Int, y: Int) -> RGBColor? {
        guard x >= 0, y >= 0, x < width, y < height else { return nil }
        let i = (y * width + x) * 4
        return RGBColor(red: bytes[i], green: bytes[i + 1], blue: bytes[i + 2])
    }
}
#endif
