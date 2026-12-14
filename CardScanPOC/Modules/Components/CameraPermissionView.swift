//
//  CameraPermissionView.swift
//  CardScanPOC
//
//  Created by Mohamed Ali on 14/12/2026.
//

import SwiftUI

struct CameraPermissionView: View {

    // MARK: - Properties

    var message: String
    var onOpenSettings: (() -> Void)?

    // MARK: - Body

    var body: some View {

        VStack(spacing: 16) {

            Image(systemName: "camera.fill")
                .font(.system(size: 45))
                .foregroundColor(.white)

            Text("Camera Access Required")
                .font(.title2.bold())
                .foregroundColor(.white)

            Text(message)
                .multilineTextAlignment(.center)
                .foregroundColor(.white.opacity(0.7))

            Button(action: openSettings) {
                Text("Open Settings")
                    .foregroundColor(.green)
            }
        }
        .padding()
    }

    // MARK: - Actions

    private func openSettings() {

        guard let url = URL(
            string: UIApplication.openSettingsURLString
        ) else {
            return
        }

        onOpenSettings?()
        UIApplication.shared.open(url)
    }
}
