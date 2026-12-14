//
//  CameraManager.swift
//  CardScanPOC
//
//  Created by Mohamed Ali on 14/12/2026.
//

import AVFoundation
import UIKit
import Combine

final class CameraManager: NSObject, ObservableObject {
    
    // MARK: - Published Properties
    @Published private(set) var isAuthorized = false
    @Published private(set) var isSessionRunning = false
    @Published private(set) var errorMessage: String?
    
    private var shouldRunSession = false
    var onFrameCaptured: ((CMSampleBuffer) -> Void)?
    
    // MARK: - Camera
    
    let session = AVCaptureSession()
    
    private let sessionQueue = DispatchQueue(
        label: "com.cardscanner.session"
    )
    
    private let videoOutputQueue = DispatchQueue(
        label: "com.cardscanner.video"
    )
    
    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private var cameraDevice: AVCaptureDevice?
    
    private var isConfigured = false
    private var photoCaptureDelegate: PhotoCaptureDelegate?
    
    // MARK: - Initialization
    override init() {
        super.init()
        checkPermission()
    }
    
    // MARK: - Permission
    func checkPermission() {
        
        switch AVCaptureDevice.authorizationStatus(for: .video) {
            
        case .authorized:
            isAuthorized = true
            configureSession()
            
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) {
                [weak self] granted in
                
                DispatchQueue.main.async {
                    self?.isAuthorized = granted
                    
                    if granted {
                        self?.configureSession()
                    } else {
                        self?.errorMessage =
                        "Camera permission was denied."
                    }
                }
            }
            
        case .denied, .restricted:
            isAuthorized = false
            errorMessage = "Please enable camera access in Settings."
            
        @unknown default:
            errorMessage = "Unknown camera authorization status."
        }
    }
    
    // MARK: - Session Configuration
    private func configureSession() {

        sessionQueue.async { [weak self] in

            guard let self = self else { return }
            guard !self.isConfigured else { return }

            self.session.beginConfiguration()

            defer {
                self.session.commitConfiguration()
            }

            self.session.sessionPreset = .photo

            guard let camera = AVCaptureDevice.default(
                .builtInWideAngleCamera,
                for: .video,
                position: .back
            ) else {
                self.publishError("Back camera is unavailable.")
                return
            }

            self.cameraDevice = camera

            do {
                try camera.lockForConfiguration()

                if camera.isFocusModeSupported(.continuousAutoFocus) {
                    camera.focusMode = .continuousAutoFocus
                }

                if camera.isExposureModeSupported(.continuousAutoExposure) {
                    camera.exposureMode = .continuousAutoExposure
                }

                if camera.isAutoFocusRangeRestrictionSupported {
                    camera.autoFocusRangeRestriction = .near
                }

                camera.isSubjectAreaChangeMonitoringEnabled = true
                camera.unlockForConfiguration()
            } catch {
                self.publishError("Unable to configure camera focus.")
            }

            do {

                let input = try AVCaptureDeviceInput(
                    device: camera
                )

                guard self.session.canAddInput(input) else {
                    self.publishError("Cannot add camera input.")
                    return
                }

                self.session.addInput(input)

                // MARK: - Photo Output

                guard self.session.canAddOutput(
                    self.photoOutput
                ) else {
                    self.publishError("Cannot add photo output.")
                    return
                }

                self.session.addOutput(self.photoOutput)

                // MARK: - Video Output

                self.videoOutput.videoSettings = [
                    kCVPixelBufferPixelFormatTypeKey as String:
                        kCVPixelFormatType_32BGRA
                ]

                self.videoOutput.alwaysDiscardsLateVideoFrames = true

                guard self.session.canAddOutput(
                    self.videoOutput
                ) else {
                    self.publishError("Cannot add video output.")
                    return
                }

                self.session.addOutput(self.videoOutput)

                if let connection = self.videoOutput.connection(
                    with: .video
                ) {
                    connection.videoOrientation = .portrait
                }

                if let connection = self.photoOutput.connection(
                    with: .video
                ) {
                    connection.videoOrientation = .portrait
                }

                // MARK: - Video Delegate

                DispatchQueue.main.async {
                    self.videoOutput.setSampleBufferDelegate(
                        self,
                        queue: self.videoOutputQueue
                    )
                }

                self.isConfigured = true

                // MARK: - Start Session

                if self.shouldRunSession {

                    self.session.startRunning()
                    self.focusOnFrameCenter()

                    DispatchQueue.main.async {
                        self.isSessionRunning =
                            self.session.isRunning
                    }
                }

            } catch {

                self.publishError(error.localizedDescription)
            }
        }
    }

    
    // MARK: - Start Session
    func startSession() {

        sessionQueue.async { [weak self] in

            guard let self = self else { return }

            self.shouldRunSession = true

            guard self.isConfigured,
                  !self.session.isRunning else {
                return
            }

            self.session.startRunning()
            self.focusOnFrameCenter()

            DispatchQueue.main.async {
                self.isSessionRunning = self.session.isRunning
            }
        }
    }

    // MARK: - Stop Session
    func stopSession() {

        sessionQueue.async { [weak self] in

            guard let self = self else { return }

            self.shouldRunSession = false

            if self.session.isRunning {
                self.session.stopRunning()
            }

            DispatchQueue.main.async {
                self.isSessionRunning = false
            }
        }
    }
    
    // MARK: - Manual Capture
    func capturePhoto(
        completion: @escaping (UIImage?) -> Void
    ) {
        
        sessionQueue.async { [weak self] in
            
            guard let self = self,
                  self.session.isRunning else {
                DispatchQueue.main.async {
                    completion(nil)
                }
                return
            }
            
            let settings = AVCapturePhotoSettings()
            
            let delegate = PhotoCaptureDelegate {
                [weak self] image in
                
                DispatchQueue.main.async {
                    self?.photoCaptureDelegate = nil
                    completion(image)
                }
            }
            
            self.photoCaptureDelegate = delegate
            
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                
                self.photoOutput.capturePhoto(
                    with: settings,
                    delegate: delegate
                )
            }
        }
    }

    // MARK: - Tap to Focus
    /// The point must be in AVCaptureDevice's normalized coordinate space.
    func focus(at point: CGPoint) {
        sessionQueue.async { [weak self] in
            guard let self,
                  let camera = self.cameraDevice,
                  camera.isFocusPointOfInterestSupported else {
                return
            }

            do {
                try self.setFocus(on: camera, at: point)
            } catch {
                self.publishError("Unable to focus camera.")
            }
        }
    }

    private func focusOnFrameCenter() {
        guard let camera = cameraDevice else { return }

        do {
            try setFocus(
                on: camera,
                at: CGPoint(x: 0.5, y: 0.5)
            )
        } catch {
            publishError("Unable to focus camera.")
        }
    }

    private func setFocus(
        on camera: AVCaptureDevice,
        at point: CGPoint
    ) throws {
        let normalizedPoint = CGPoint(
            x: min(max(point.x, 0), 1),
            y: min(max(point.y, 0), 1)
        )

        try camera.lockForConfiguration()
        defer { camera.unlockForConfiguration() }

        if camera.isFocusPointOfInterestSupported {
            camera.focusPointOfInterest = normalizedPoint
        }

        // Keep autofocus active so the lens can continue adapting after the
        // initial center focus or after a user tap.
        if camera.isFocusModeSupported(.continuousAutoFocus) {
            camera.focusMode = .continuousAutoFocus
        }

        if camera.isExposurePointOfInterestSupported {
            camera.exposurePointOfInterest = normalizedPoint

            if camera.isExposureModeSupported(.continuousAutoExposure) {
                camera.exposureMode = .continuousAutoExposure
            }
        }

        camera.isSubjectAreaChangeMonitoringEnabled = true
    }
}

extension CameraManager {
    // MARK: - Helpers
    private func publishError(_ message: String) {
        DispatchQueue.main.async { [weak self] in
            self?.errorMessage = message
        }
    }
}

extension CameraManager: AVCaptureVideoDataOutputSampleBufferDelegate {

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        onFrameCaptured?(sampleBuffer)
    }
}
