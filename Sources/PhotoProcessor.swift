import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins

enum PhotoFilter: String, CaseIterable, Identifiable {
    case none = "Original"
    case mono = "Mono"
    case noir = "Noir"
    case warm = "Warm"
    case fade = "Fade"
    case vivid = "Vivid"

    var id: String { rawValue }
}

enum PhotoProcessor {
    private static let context = CIContext()

    static func apply(_ filter: PhotoFilter, to image: UIImage) -> UIImage {
        let upright = normalized(image)
        guard filter != .none, let input = CIImage(image: upright) else { return upright }

        let output: CIImage?
        switch filter {
        case .none:
            output = input
        case .mono:
            let f = CIFilter.photoEffectMono()
            f.inputImage = input
            output = f.outputImage
        case .noir:
            let f = CIFilter.photoEffectNoir()
            f.inputImage = input
            output = f.outputImage
        case .warm:
            let f = CIFilter.sepiaTone()
            f.inputImage = input
            f.intensity = 0.3
            output = f.outputImage
        case .fade:
            let f = CIFilter.photoEffectFade()
            f.inputImage = input
            output = f.outputImage
        case .vivid:
            let f = CIFilter.colorControls()
            f.inputImage = input
            f.saturation = 1.4
            f.contrast = 1.1
            output = f.outputImage
        }

        guard let result = output,
              let cgImage = context.createCGImage(result, from: result.extent) else {
            return upright
        }
        return UIImage(cgImage: cgImage, scale: upright.scale, orientation: .up)
    }

    /// Redraws the image so its pixels are upright (bakes in EXIF rotation).
    private static func normalized(_ image: UIImage) -> UIImage {
        guard image.imageOrientation != .up else { return image }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = image.scale
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }
}
