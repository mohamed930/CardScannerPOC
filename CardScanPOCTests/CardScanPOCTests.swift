//
//  CardScanPOCTests.swift
//  CardScanPOCTests
//
//  Created by Mohamed Ali on 12/12/2026.
//

import Testing
@testable import CardScanPOC

struct CardScanPOCTests {

    @Test func recognizesSplitCardNumber() {
        let card = BankCardRecognizer.makeBankCard(from: [
            "NATIONAL BANK OF EGYPT",
            "4111",
            "1111",
            "1111",
            "1111",
            "VALID THRU 09/31",
            "MOHAMED ALI IBRAHIM"
        ])

        #expect(card?.cardNumber == "4111 1111 1111 1111")
        #expect(card?.cardHolder == "MOHAMED ALI IBRAHIM")
        #expect(card?.expiryDate == "09/31")
        #expect(card?.brand == .visa)
    }

    @Test func correctsCommonOCRConfusionsInCardNumber() {
        let card = BankCardRecognizer.makeBankCard(from: [
            "4I11 1I11 11I1 1111",
            "VALID THRU 09/31"
        ])

        #expect(card?.cardNumber == "4111 1111 1111 1111")
    }

    @Test func rejectsShortHolderNoiseAndRecognizesMeeza() {
        let card = BankCardRecognizer.makeBankCard(from: [
            "MEEZA",
            "Ln N",
            "VALID THRU 09/31"
        ])

        #expect(card?.cardHolder == "")
        #expect(card?.brand == .meeza)
    }

    @Test func recognizesArabicCardHolder() {
        let card = BankCardRecognizer.makeBankCard(from: [
            "MEEZA",
            "VALID THRU 02/31",
            "محمد علي ابراهيم"
        ])

        #expect(card?.cardHolder == "محمد علي ابراهيم")
    }

    @Test func rejectsMisspelledBankNameAsHolder() {
        let card = BankCardRecognizer.makeBankCard(from: [
            "HOUSING DEVELOPMENT BANL",
            "VALID THRU 02/31"
        ])

        #expect(card?.cardHolder == "")
    }

}
