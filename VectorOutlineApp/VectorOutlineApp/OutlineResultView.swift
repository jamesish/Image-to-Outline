import SwiftUI

struct OutlineResultView: View {
    @EnvironmentObject private var router: AppRouter
    @State private var svgURL: URL?
    @State private var gridScale: GridScale?
    @State private var isProcessing = true
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            // SVG preview
            ZStack {
                Color(UIColor.systemBackground)
                    .overlay(dotGrid)

                if isProcessing {
                    VStack(spacing: 12) {
                        ProgressView().scaleEffect(1.4)
                        Text("Generating outline…")
                            .font(.callout)
                            .foregroundColor(.secondary)
                    }
                } else if let points = router.contourResult?.normalizedPoints, !points.isEmpty {
                    ContourPathView(points: points)
                        .padding(28)
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.largeTitle)
                            .foregroundColor(.secondary)
                        Text(errorMessage ?? "No outline detected.\nTry adjusting the sliders.")
                            .font(.callout)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Controls
            VStack(spacing: 14) {
                if let scale = gridScale, !isProcessing, scale.widthMM > 0 {
                    HStack(spacing: 6) {
                        Image(systemName: "ruler").foregroundColor(.secondary)
                        Text(String(format: "Object size: ~%.0f mm × %.0f mm",
                                    scale.widthMM, scale.heightMM))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                }

                if let url = svgURL {
                    ShareLink(item: url, preview: SharePreview("outline.svg")) {
                        Label("Export SVG", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Color.accentColor)
                            .foregroundColor(.white)
                            .cornerRadius(14)
                            .font(.headline)
                    }
                }

                Button(action: { router.popToRoot() }) {
                    Label("Start Over", systemImage: "arrow.counterclockwise")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.secondary.opacity(0.15))
                        .foregroundColor(.primary)
                        .cornerRadius(14)
                        .font(.headline)
                }
            }
            .padding(20)
            .background(Color(UIColor.systemBackground))
        }
        .navigationTitle("Outline")
        .navigationBarTitleDisplayMode(.inline)
        .task { await buildOutput() }
    }

    private var dotGrid: some View {
        Canvas { context, size in
            let spacing: CGFloat = 20
            var x: CGFloat = 0
            while x < size.width {
                var y: CGFloat = 0
                while y < size.height {
                    let rect = CGRect(x: x - 0.75, y: y - 0.75, width: 1.5, height: 1.5)
                    context.fill(Path(ellipseIn: rect), with: .color(.secondary.opacity(0.25)))
                    y += spacing
                }
                x += spacing
            }
        }
    }

    private func buildOutput() async {
        guard
            let result = router.contourResult,
            let image = router.selectedImage
        else {
            await MainActor.run {
                isProcessing = false
                errorMessage = "No image data available"
            }
            return
        }

        async let scaleTask = GridScaleDetector.detect(image: image, contourPoints: result.normalizedPoints)
        let scale = await scaleTask

        let svgString = SVGGenerator.generate(
            contourPoints: result.normalizedPoints,
            imageSize: result.imageSize,
            realWorldWidthMM: scale?.widthMM,
            realWorldHeightMM: scale?.heightMM
        )

        guard !svgString.isEmpty else {
            await MainActor.run { isProcessing = false }
            return
        }

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("outline.svg")
        do {
            try svgString.write(to: url, atomically: true, encoding: .utf8)
            await MainActor.run {
                gridScale = scale
                svgURL = url
                isProcessing = false
            }
        } catch {
            await MainActor.run {
                isProcessing = false
                errorMessage = "Could not save SVG file"
            }
        }
    }
}

// MARK: - Contour canvas preview

struct ContourPathView: View {
    let points: [CGPoint]

    var body: some View {
        Canvas { context, size in
            guard points.count >= 3 else { return }

            // Compute normalized bounding box
            let xs = points.map { Double($0.x) }
            let ys = points.map { Double($0.y) }
            let minX = xs.min()!; let maxX = xs.max()!
            let minY = ys.min()!; let maxY = ys.max()!
            let rangeX = max(maxX - minX, 0.001)
            let rangeY = max(maxY - minY, 0.001)

            // Aspect-preserving fit
            let scaleX = size.width / rangeX
            let scaleY = size.height / rangeY
            let s = min(scaleX, scaleY)
            let offsetX = (size.width - rangeX * s) / 2
            let offsetY = (size.height - rangeY * s) / 2

            func map(_ pt: CGPoint) -> CGPoint {
                CGPoint(
                    x: (Double(pt.x) - minX) * s + offsetX,
                    y: (maxY - Double(pt.y)) * s + offsetY  // flip Y (Vision Y=0 is bottom)
                )
            }

            var path = Path()
            path.move(to: map(points[0]))
            for pt in points.dropFirst() {
                path.addLine(to: map(pt))
            }
            path.closeSubpath()

            context.stroke(path, with: .color(.black), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
        }
    }
}
