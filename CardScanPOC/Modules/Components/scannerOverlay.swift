//
//  scannerOverlay.swift
//  CardScanPOC
//
//  Created by Mohamed Ali on 14/12/2026.
//

import SwiftUI

struct ScannerOverlay: View {

    var isAligned: Bool

    private var borderColor: Color {
        isAligned ? .green : .white
    }

    var body: some View {

        GeometryReader { geometry in

            let frame = ScannerLayout.overlayRect(in: geometry.size)

            RoundedRectangle(cornerRadius: 16)
                .stroke(
                    borderColor,
                    style: StrokeStyle(
                        lineWidth: 3,
                        dash: [10, 5]
                    )
                )
                .frame(width: frame.width, height: frame.height)
                .position(
                    x: frame.midX,
                    y: frame.midY
                )
                .animation(
                    .easeInOut(duration: 0.2),
                    value: isAligned
                )
        }
        .allowsHitTesting(false)
    }
}
