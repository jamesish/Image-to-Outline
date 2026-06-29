import SwiftUI

struct AdjustmentView: View {
    @EnvironmentObject private var router: AppRouter
    @State private var processedImage: UIImage?
    @State private var showProcessed = true
    @State private var isPreviewUpdating = false
    @State private var isDetecting = false
    @State private var debounceItem: DispatchWorkItem?

    var body: some View {
        VStack(spacing: 0) {
            // Image preview
            ZStack {
                Color.black

                if showProcessed, let preview = processedImage {
                    Image(uiImage: preview)
                        .resizable()
                        .scaledToFit()
                        .animation(.easeInOut(duration: 0.12), value: showProcessed)
                } else if let original = router.selectedImage {
                    Image(uiImage: original)
                        .resizable()
                        .scaledToFit()
                }

                if isPreviewUpdating {
                    Color.black.opacity(0.25)
                    ProgressView().tint(.white).scaleEffect(1.4)
                }

                // Tap-to-toggle badge
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Text(showProcessed ? "processed" : "original")
                            .font(.caption2.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
                            .padding(12)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture { showProcessed.toggle() }

            // Controls
            VStack(spacing: 18) {
                sliderRow(
                    label: "Contrast",
                    value: $router.contrast,
                    range: 0.5...3.0,
                    format: "%.1f"
                )

                sliderRow(
                    label: "Threshold",
                    value: $router.threshold,
                    range: 0.0...1.0,
                    format: "%.2f"
                )

                Button(action: runDetection) {
                    ZStack {
                        if isDetecting {
                            ProgressView().tint(.white)
                        } else {
                            Label("Detect Outline", systemImage: "wand.and.stars")
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(isDetecting ? Color.accentColor.opacity(0.7) : Color.accentColor)
                    .foregroundColor(.white)
                    .cornerRadius(14)
                    .font(.headline)
                }
                .disabled(isDetecting || isPreviewUpdating)
                .animation(.easeInOut(duration: 0.15), value: isDetecting)
            }
            .padding(20)
            .background(Color(UIColor.systemBackground))
        }
        .navigationTitle("Adjust")
        .navigationBarTitleDisplayMode(.inline)
        .task { refreshPreview() }
    }

    @ViewBuilder
    private func sliderRow(
        label: String,
        value: Binding<Float>,
        range: ClosedRange<Float>,
        format: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label).font(.subheadline.bold())
                Spacer()
                Text(String(format: format, value.wrappedValue))
                    .font(.subheadline.monospacedDigit())
                    .foregroundColor(.secondary)
            }
            Slider(value: value, in: range)
                .onChange(of: value.wrappedValue) { _, _ in schedulePreviewRefresh() }
        }
    }

    private func schedulePreviewRefresh() {
        debounceItem?.cancel()
        let item = DispatchWorkItem { refreshPreview() }
        debounceItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: item)
    }

    private func refreshPreview() {
        guard let image = router.selectedImage else { return }
        isPreviewUpdating = true
        let contrast = router.contrast
        let threshold = router.threshold

        Task.detached(priority: .userInitiated) {
            let result = ImagePreprocessor.process(
                image: image.downscaled(maxDimension: 800),
                contrast: contrast,
                threshold: threshold
            )
            await MainActor.run {
                processedImage = result
                isPreviewUpdating = false
            }
        }
    }

    private func runDetection() {
        guard let image = router.selectedImage else { return }
        isDetecting = true
        let contrast = router.contrast
        let threshold = router.threshold

        Task {
            let result = await ContourDetector.detect(image: image, contrast: contrast, threshold: threshold)
            await MainActor.run {
                isDetecting = false
                if let result {
                    router.contourResult = result
                    router.navigate(to: .result)
                }
            }
        }
    }
}
