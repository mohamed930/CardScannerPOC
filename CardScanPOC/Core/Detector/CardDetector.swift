//
//  CardDetector.swift
//  CardScanPOC
//

import AVFoundation
import CoreGraphics
import ImageIO
import Vision

/// The geometry used by both the SwiftUI overlay and Vision.
/// Keeping these values in one place prevents the frame shown to the user
/// from drifting away from the area used for alignment.
enum ScannerLayout {

    static let widthRatio: CGFloat = 0.88
    static let cardAspectRatio: CGFloat = 1.586

    /// The visible frame in the SwiftUI preview, expressed as a fraction of
    /// the preview's bounds.
    static func overlayRect(in size: CGSize) -> CGRect {
        guard size.width > 0, size.height > 0 else { return .zero }

        let width = size.width * widthRatio
        let height = width / cardAspectRatio

        return CGRect(
            x: (size.width - width) / 2,
            y: (size.height - height) / 2,
            width: width,
            height: height
        )
    }

    /// Converts the overlay frame from the preview's coordinate space to
    /// Vision's normalized, top-left coordinate space. The conversion takes
    /// `.resizeAspectFill` cropping into account.
    static func visionTargetRect(
        previewAspect: CGFloat,
        imageAspect: CGFloat
    ) -> CGRect {
        guard previewAspect > 0, imageAspect > 0 else { return .zero }

        let visibleWidth = min(1, previewAspect / imageAspect)
        let visibleHeight = min(1, imageAspect / previewAspect)
        let cropX = (1 - visibleWidth) / 2
        let cropY = (1 - visibleHeight) / 2

        let overlayHeight = widthRatio * previewAspect / cardAspectRatio

        return CGRect(
            x: cropX + (1 - widthRatio) * visibleWidth / 2,
            y: cropY + (1 - overlayHeight) * visibleHeight / 2,
            width: widthRatio * visibleWidth,
            height: overlayHeight * visibleHeight
        )
    }
}

final class CardDetector {

    private let request: VNDetectRectanglesRequest
    private let alignmentThreshold: CGFloat = 0.85

    private let previewAspectLock = NSLock()
    private var previewAspect: CGFloat = 0.53

    init() {
        request = VNDetectRectanglesRequest()
        request.minimumConfidence = 0.45
        request.minimumSize = 0.12
        request.maximumObservations = 10
        request.quadratureTolerance = 30
    }

    /// Called from the view before the camera starts. The value is kept
    /// separately because the Vision queue and SwiftUI's main thread differ.
    func updatePreviewSize(_ size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }

        previewAspectLock.lock()
        previewAspect = size.width / size.height
        previewAspectLock.unlock()
    }

    func detect(in sampleBuffer: CMSampleBuffer) -> Bool {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            return false
        }

        let imageWidth = CGFloat(CVPixelBufferGetWidth(pixelBuffer))
        let imageHeight = CGFloat(CVPixelBufferGetHeight(pixelBuffer))
        let imageAspect = min(imageWidth, imageHeight) / max(imageWidth, imageHeight)
        let targetRect = ScannerLayout.visionTargetRect(
            previewAspect: currentPreviewAspect,
            imageAspect: imageAspect
        )

        // AVCaptureVideoDataOutput can provide either the native landscape
        // sensor buffer or an already-rotated portrait buffer, depending on
        // the connection/device. Do not rotate an already portrait buffer a
        // second time.
        let imageOrientation: CGImagePropertyOrientation =
            imageWidth > imageHeight ? .right : .up

        let handler = VNImageRequestHandler(
            cvPixelBuffer: pixelBuffer,
            orientation: imageOrientation,
            options: [:]
        )

        do {
            try handler.perform([request])

            guard let observations = request.results else {
                return false
            }

            return observations.contains { observation in
                isAligned(
                    observation: observation,
                    with: targetRect
                )
            }
        } catch {
            return false
        }
    }

    private var currentPreviewAspect: CGFloat {
        previewAspectLock.lock()
        defer { previewAspectLock.unlock() }
        return previewAspect
    }

    private func isAligned(
        observation: VNRectangleObservation,
        with targetRect: CGRect
    ) -> Bool {
        guard observation.confidence >= 0.45,
              targetRect.isNull == false,
              observation.boundingBox.isNull == false else {
            return false
        }

        // Vision uses a bottom-left origin. Convert it to the top-left
        // origin used by the overlay and by visionTargetRect(...).
        let box = observation.boundingBox
        let cardRect = CGRect(
            x: box.minX,
            y: 1 - box.maxY,
            width: box.width,
            height: box.height
        )

        guard cardRect.width > 0, cardRect.height > 0 else { return false }

        let intersection = targetRect.intersection(cardRect)
        guard intersection.isNull == false else { return false }

        let cardCoverage = intersection.area / cardRect.area
        let frameCoverage = intersection.area / targetRect.area

        // A small amount of perspective and hand movement is expected. The
        // previous implementation required full containment with a 2.5%
        // margin, which made the button stay disabled even for a clearly
        // usable card. Require 85% of the detected card and most of the
        // frame instead.
        return cardCoverage >= alignmentThreshold
            && frameCoverage >= 0.45
    }
}

private extension CGRect {
    var area: CGFloat {
        guard width > 0, height > 0 else { return 0 }
        return width * height
    }
}
