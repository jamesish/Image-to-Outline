import CoreImage
import UIKit

struct ImagePreprocessor {
    static func process(image: UIImage, contrast: Float, threshold: Float) -> UIImage? {
        guard let cgImage = toCGImage(image: image, contrast: contrast, threshold: threshold) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    static func toCGImage(image: UIImage, contrast: Float, threshold: Float) -> CGImage? {
        guard let ciImage = CIImage(image: image) else { return nil }

        guard let contrasted = applyContrast(to: ciImage, value: contrast) else { return nil }
        let thresholded = applyThreshold(to: contrasted, value: threshold)

        let context = CIContext(options: [.useSoftwareRenderer: false])
        return context.createCGImage(thresholded, from: thresholded.extent)
    }

    private static func applyContrast(to image: CIImage, value: Float) -> CIImage? {
        let filter = CIFilter(name: "CIColorControls")
        filter?.setValue(image, forKey: kCIInputImageKey)
        filter?.setValue(value, forKey: kCIInputContrastKey)
        return filter?.outputImage
    }

    private static func applyThreshold(to image: CIImage, value: Float) -> CIImage {
        // Try CIColorThreshold first (iOS 10+)
        if let filter = CIFilter(name: "CIColorThreshold") {
            filter.setValue(image, forKey: kCIInputImageKey)
            filter.setValue(value, forKey: "inputThreshold")
            if let output = filter.outputImage {
                return output
            }
        }
        // Fallback: use a color matrix to approximate threshold
        // Boost contrast heavily then clamp
        let boostFilter = CIFilter(name: "CIColorControls")
        boostFilter?.setValue(image, forKey: kCIInputImageKey)
        boostFilter?.setValue(Float(10.0), forKey: kCIInputContrastKey)
        boostFilter?.setValue(Float(0.5 - value), forKey: kCIInputBrightnessKey)
        return boostFilter?.outputImage ?? image
    }
}
