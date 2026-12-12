//
//  CardScannerViewModel.swift
//  CardScanPOC
//
//  Created by Mohamed Ali on 12/12/2026.
//

import Foundation
import Combine

@MainActor
class CardScannerViewModel: ObservableObject {
    var coordinator: CardScannerCoordinator?
    
    @Published var isScanning = false
    @Published var scannedCard: BankCard?
    @Published var errorMessage: String?
    
    func startScanning() {
        isScanning = true
        scannedCard = nil
        errorMessage = nil
    }

    func stopScanning() {
        isScanning = false
    }

    func handleScannedCard(_ card: BankCard) {
        scannedCard = card
        isScanning = false
    }
}
