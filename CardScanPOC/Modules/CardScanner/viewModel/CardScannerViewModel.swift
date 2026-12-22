//
//  CardScannerViewModel.swift
//  CardScanPOC
//
//  Created by Mohamed Ali on 12/12/2026.
//


import SwiftUI
import Combine
import AVFoundation

final class CardScannerViewModel: ObservableObject {
    
    weak var coordinator: CardScannerCoordinator?

    let cameraManager = CameraManager()

    @Published var capturedImage: UIImage?
    @Published private(set) var scannedCard: BankCard?
    @Published var isShowingResult = false
    @Published var isCapturing = false

    @Published private(set) var isCardDetected = false
    @Published private(set) var isCardAligned = false

    private let cardDetector = CardDetector()
    private let bankCardRecognizer = BankCardRecognizer()

    private var stableFrameCount = 0
    private let requiredStableFrames = 5

    init() {

        cameraManager.onFrameCaptured = { [weak self] sampleBuffer in

            guard let self = self else { return }

            let isAligned = self.cardDetector.detect(
                in: sampleBuffer
            )

            if isAligned {
                self.stableFrameCount += 1
            } else {
                self.stableFrameCount = 0
            }

            let isStable =
                self.stableFrameCount >= self.requiredStableFrames

            DispatchQueue.main.async {

                self.isCardDetected = isAligned
                self.isCardAligned = isStable
            }
        }
    }

    func startScanning() {
        cameraManager.startSession()
    }

    func updatePreviewSize(_ size: CGSize) {
        cardDetector.updatePreviewSize(size)
    }

    func focusCamera(at point: CGPoint) {
        cameraManager.focus(at: point)
    }

    func stopScanning() {
        cameraManager.stopSession()
        stableFrameCount = 0

        DispatchQueue.main.async { [weak self] in
            self?.isCardDetected = false
            self?.isCardAligned = false
        }
    }

    func captureCard() {

        guard isCardAligned, !isCapturing else {
            return
        }

        isCapturing = true

        cameraManager.capturePhoto { [weak self] image in

            guard let self = self else { return }

            self.isCapturing = false

            guard let image = image else { return }

            self.capturedImage = image
            self.isShowingResult = true

            self.bankCardRecognizer.recognize(image: image) { [weak self] card in
                DispatchQueue.main.async {
                    self?.scannedCard = card

                    if let card {
                        print("🪪 \(card)")
                    } else {
                        print("🪪 BankCard: no card data recognized")
                    }
                }
            }
        }
    }
}
