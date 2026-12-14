//
//  CardScannerView.swift
//  CardScanPOC
//
//  Created by Mohamed Ali on 12/12/2026.
//


import SwiftUI

struct CardScannerView: View {

    @ObservedObject var viewModel: CardScannerViewModel

    var body: some View {

        GeometryReader { geometry in
            ZStack {

                Color.black
                    .ignoresSafeArea()

                if viewModel.cameraManager.isAuthorized {

                    CameraPreview(
                        session: viewModel.cameraManager.session,
                        onTapToFocus: { point in
                            viewModel.focusCamera(at: point)
                        }
                    )
                    .ignoresSafeArea()

                    ScannerOverlay(
                        isAligned: viewModel.isCardAligned
                    )

                } else {

                    CameraPermissionView(
                        message: viewModel.cameraManager.errorMessage ??
                        "Please allow camera access to scan your bank card."
                    )
                }

                VStack {

                    HStack {
                        Text("Scan Your Card")
                            .font(.title2.bold())
                            .foregroundColor(.white)

                        Spacer()
                    }
                    .padding()

                    Spacer()

                    VStack(spacing: 6) {
                        Text("Position your card inside the frame")
                            .font(.subheadline)
                            .foregroundColor(.white)

                        Text("Tap the card to focus")
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.75))
                    }
                    .padding(.bottom, 25)

                    captureButton
                }
            }
            .onAppear {
                viewModel.updatePreviewSize(geometry.size)
                viewModel.startScanning()
            }
            .onDisappear {
                viewModel.stopScanning()
            }
        }
    }

    
    private var captureButton: some View {

        Button {
            viewModel.captureCard()
        } label: {

            ZStack {

                Circle()
                    .fill(
                        viewModel.isCardAligned
                        ? Color.green
                        : Color.gray
                    )
                    .frame(width: 72, height: 72)

                Circle()
                    .stroke(Color.white, lineWidth: 4)
                    .frame(width: 62, height: 62)

                if viewModel.isCapturing {
                    ProgressView()
                        .tint(.white)
                }
            }
        }
        .disabled(
            !viewModel.isCardAligned ||
            viewModel.isCapturing
        )
        .opacity(viewModel.isCardAligned ? 1 : 0.5)
        .animation(.easeInOut(duration: 0.2), value: viewModel.isCardAligned)
        .padding(.bottom, 30)
    }
}


//
//#Preview {
//    CardScannerView(viewModel: CardScannerViewModel())
//}
