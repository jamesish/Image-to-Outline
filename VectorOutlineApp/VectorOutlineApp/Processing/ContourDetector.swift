import Vision
import UIKit
import CoreImage

struct ContourDetectionResult {
    let normalizedPoints: [CGPoint]
    let imageSize: CGSize
}

struct ContourDetector {
    static func detect(image: UIImage, contrast: Float, threshold: Float) async -> ContourDetectionResult? {
        let prepared = image.fixedOrientation().downscaled()

        guard let cgImage = ImagePreprocessor.toCGImage(
            image: prepared,
            contrast: contrast,
            threshold: threshold
        ) else { return nil }

        return await withCheckedContinuation { continuation in
            let request = VNDetectContoursRequest()
            request.contrastAdjustment = 1.0
            request.maximumImageDimension = 512
            request.detectsDarkOnLight = true

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(returning: nil)
                return
            }

            guard
                let observation = request.results?.first as? VNContoursObservation,
                let topContour = observation.topLevelContours.first
            else {
                continuation.resume(returning: nil)
                return
            }

            let points = topContour.normalizedPoints.map {
                CGPoint(x: CGFloat($0.x), y: CGFloat($0.y))
            }
            let imageSize = CGSize(width: cgImage.width, height: cgImage.height)
            continuation.resume(returning: ContourDetectionResult(
                normalizedPoints: points,
                imageSize: imageSize
            ))
        }
    }
}
