//
//  BankCard.swift
//  CardScanPOC
//
//  Created by Mohamed Ali on 12/12/2026.
//


import Foundation

enum CardBrand: CustomStringConvertible, Equatable {
    case visa
    case mastercard
    case meeza
    case unknown

    var description: String {
        switch self {
        case .visa:
            return "visa"
        case .mastercard:
            return "mastercard"
        case .meeza:
            return "meeza"
        case .unknown:
            return "unknown"
        }
    }
}

struct BankCard: Identifiable, CustomStringConvertible {
    let id = UUID()

    var cardNumber: String
    var cardHolder: String
    var expiryDate: String
    var brand: CardBrand

    var description: String {
        "BankCard(cardNumber: \(cardNumber), " +
        "cardHolder: \(cardHolder), " +
        "expiryDate: \(expiryDate), " +
        "brand: \(brand))"
    }
}
