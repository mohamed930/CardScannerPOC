//
//  CameraPreview.swift
//  CardScanPOC
//
//  Created by Mohamed Ali on 14/12/2026.
//

import SwiftUI
import AVFoundation

struct CameraPreview: UIViewRepresentable {

    let session: AVCaptureSession
    let onTapToFocus: (CGPoint) -> Void

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()

        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        view.previewLayer.connection?.videoOrientation = .portrait
        view.onTapToFocus = onTapToFocus

        return view
    }

    func updateUIView(
        _ uiView: PreviewView,
        context: Context
    ) {
        if uiView.previewLayer.session !== session {
            uiView.previewLayer.session = session
        }

        uiView.previewLayer.connection?.videoOrientation = .portrait
        uiView.onTapToFocus = onTapToFocus
    }
}

final class PreviewView: UIView {

    var onTapToFocus: ((CGPoint) -> Void)?

    private let focusIndicator: UIView = {
        let view = UIView(frame: CGRect(x: 0, y: 0, width: 72, height: 72))
        view.layer.borderColor = UIColor.systemYellow.cgColor
        view.layer.borderWidth = 2
        view.layer.cornerRadius = 8
        view.alpha = 0
        view.isUserInteractionEnabled = false
        return view
    }()

    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    var previewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        configureFocusInteraction()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureFocusInteraction()
    }

    private func configureFocusInteraction() {
        addSubview(focusIndicator)
        addGestureRecognizer(
            UITapGestureRecognizer(
                target: self,
                action: #selector(handleFocusTap(_:))
            )
        )
    }

    @objc private func handleFocusTap(
        _ gestureRecognizer: UITapGestureRecognizer
    ) {
        let layerPoint = gestureRecognizer.location(in: self)
        let devicePoint = previewLayer.captureDevicePointConverted(
            fromLayerPoint: layerPoint
        )

        showFocusIndicator(at: layerPoint)
        onTapToFocus?(devicePoint)
    }

    private func showFocusIndicator(at point: CGPoint) {
        focusIndicator.layer.removeAllAnimations()
        focusIndicator.center = point
        focusIndicator.transform = CGAffineTransform(scaleX: 1.25, y: 1.25)
        focusIndicator.alpha = 1

        UIView.animate(
            withDuration: 0.25,
            animations: {
                self.focusIndicator.transform = .identity
            },
            completion: { _ in
                UIView.animate(
                    withDuration: 0.35,
                    delay: 0.8,
                    options: [],
                    animations: {
                        self.focusIndicator.alpha = 0
                    }
                )
            }
        )
    }
}
