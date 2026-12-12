//
//  BankCard.swift
//  CardScanPOC
//
//  Created by Mohamed Ali on 12/12/2026.
//


import Foundation

enum CardBrand {
    case visa
    case mastercard
    case mizza
    case unknown
}

struct BankCard: Identifiable {
    let id = UUID()

    var cardNumber: String
    var cardHolder: String
    var expiryDate: String
    var brand: CardBrand
}
