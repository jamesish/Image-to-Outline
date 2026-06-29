import Vision
import UIKit

struct GridScale {
    let pixelsPerMM: Double
    let widthMM: Double
    let heightMM: Double
}

struct GridScaleDetector {
    static let gridSquareSizeMM: Double = 10.0

    static func detect(image: UIImage, contourPoints: [CGPoint]) async -> GridScale? {
        let prepared = image.fixedOrientation().downscaled()
        guard let cgImage = prepared.cgImage else {
            return fallback(for: prepared, contourPoints: contourPoints)
        }

        return await withCheckedContinuation { continuation in
            let request = VNDetectRectanglesRequest()
            request.minimumAspectRatio = 0.7
            request.maximumAspectRatio = 1.3
            request.minimumSize = 0.03
            request.maximumObservations = 30

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(returning: fallback(for: prepared, contourPoints: contourPoints))
                return
            }

            guard
                let results = request.results as? [VNRectangleObservation],
                results.count >= 4
            else {
                continuation.resume(returning: fallback(for: prepared, contourPoints: contourPoints))
                return
            }

            let pixelsPerSquare = medianRectangleSize(rectangles: results, imageSize: prepared.size)
            let pixelsPerMM = pixelsPerSquare / gridSquareSizeMM
            let scale = objectSize(
                contourPoints: contourPoints,
                pixelsPerMM: pixelsPerMM,
                imageSize: prepared.size
            )
            continuation.resume(returning: scale)
        }
    }

    private static func medianRectangleSize(
        rectangles: [VNRectangleObservation],
        imageSize: CGSize
    ) -> Double {
        let sizes = rectangles.map { r -> Double in
            let w = Double(r.boundingBox.width * imageSize.width)
            let h = Double(r.boundingBox.height * imageSize.height)
            return (w + h) / 2.0
        }.sorted()
        return sizes[sizes.count / 2]
    }

    private static func objectSize(
        contourPoints: [CGPoint],
        pixelsPerMM: Double,
        imageSize: CGSize
    ) -> GridScale {
        guard !contourPoints.isEmpty else {
            return GridScale(pixelsPerMM: pixelsPerMM, widthMM: 0, heightMM: 0)
        }
        let xs = contourPoints.map { Double($0.x) }
        let ys = contourPoints.map { Double($0.y) }
        let widthNorm = (xs.max() ?? 1) - (xs.min() ?? 0)
        let heightNorm = (ys.max() ?? 1) - (ys.min() ?? 0)
        let widthPx = widthNorm * Double(imageSize.width)
        let heightPx = heightNorm * Double(imageSize.height)
        return GridScale(
            pixelsPerMM: pixelsPerMM,
            widthMM: widthPx / pixelsPerMM,
            heightMM: heightPx / pixelsPerMM
        )
    }

    private static func fallback(for image: UIImage, contourPoints: [CGPoint]) -> GridScale {
        // Assume image is ~200mm wide as a default (reasonable desk photo)
        let pxPerMM = Double(image.size.width) / 200.0
        return objectSize(contourPoints: contourPoints, pixelsPerMM: pxPerMM, imageSize: image.size)
    }
}
