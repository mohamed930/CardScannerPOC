//
//  BankCardRecognizer.swift
//  CardScanPOC
//

import ImageIO
import UIKit
import Vision

final class BankCardRecognizer {

    private let recognitionQueue = DispatchQueue(
        label: "com.cardscanner.bank-card-recognition",
        qos: .userInitiated
    )

    func recognize(
        image: UIImage,
        completion: @escaping (BankCard?) -> Void
    ) {
        recognitionQueue.async {
            guard let cgImage = image.cgImage else {
                completion(nil)
                return
            }

            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false
            request.recognitionLanguages = ["en-US"]
            request.minimumTextHeight = 0.012

            let handler = VNImageRequestHandler(
                cgImage: cgImage,
                orientation: image.imageOrientation.cgImagePropertyOrientation,
                options: [:]
            )

            do {
                try handler.perform([request])

                let texts = (request.results ?? []).compactMap {
                    $0.topCandidates(1).first?.string
                }

                completion(Self.makeBankCard(from: texts))
            } catch {
                completion(nil)
            }
        }
    }

    private static func makeBankCard(from texts: [String]) -> BankCard? {
        let cardNumber = findCardNumber(in: texts)
        let expiryDate = findExpiryDate(in: texts)
        let cardHolder = findCardHolder(in: texts)
        let brand = findBrand(in: texts, cardNumber: cardNumber)

        guard !cardNumber.isEmpty
                || !cardHolder.isEmpty
                || !expiryDate.isEmpty else {
            return nil
        }

        return BankCard(
            cardNumber: cardNumber,
            cardHolder: cardHolder,
            expiryDate: expiryDate,
            brand: brand
        )
    }

    private static func findCardNumber(in texts: [String]) -> String {
        for text in texts {
            let digits = text.filter(\.isNumber)

            if (13...19).contains(digits.count) {
                return formatCardNumber(digits)
            }
        }

        return ""
    }

    private static func findExpiryDate(in texts: [String]) -> String {
        let pattern = #"(?<!\d)(0[1-9]|1[0-2])\s*[/\-]\s*(\d{2,4})(?!\d)"#

        for text in texts {
            if let range = text.range(
                of: pattern,
                options: .regularExpression
            ) {
                return String(text[range])
                    .replacingOccurrences(of: " ", with: "")
            }
        }

        return ""
    }

    private static func findCardHolder(in texts: [String]) -> String {
        let excludedWords = [
            "BANQUE", "MISr", "BANK", "VISA", "MASTERCARD",
            "TITANIUM", "GOOD", "THRU", "VALID"
        ]

        return texts.first { text in
            let cleaned = text
                .uppercased()
                .filter { $0.isLetter || $0 == " " }
                .trimmingCharacters(in: .whitespacesAndNewlines)

            let words = cleaned.split(separator: " ")

            return words.count >= 2
                && words.allSatisfy { word in
                    !excludedWords.contains(String(word))
                }
        } ?? ""
    }

    private static func findBrand(
        in texts: [String],
        cardNumber: String
    ) -> CardBrand {
        let text = texts.joined(separator: " ").lowercased()

        if text.contains("visa") {
            return .visa
        }

        if text.contains("mastercard") {
            return .mastercard
        }

        if cardNumber.hasPrefix("4") {
            return .visa
        }

        if cardNumber.hasPrefix("2") || cardNumber.hasPrefix("5") {
            return .mastercard
        }

        return .unknown
    }

    private static func formatCardNumber(_ digits: String) -> String {
        stride(from: 0, to: digits.count, by: 4)
            .map { offset in
                let start = digits.index(digits.startIndex, offsetBy: offset)
                let end = digits.index(
                    start,
                    offsetBy: min(4, digits.distance(from: start, to: digits.endIndex))
                )
                return String(digits[start..<end])
            }
            .joined(separator: " ")
    }
}

private extension UIImage.Orientation {
    var cgImagePropertyOrientation: CGImagePropertyOrientation {
        switch self {
        case .up:
            return .up
        case .down:
            return .down
        case .left:
            return .left
        case .right:
            return .right
        case .upMirrored:
            return .upMirrored
        case .downMirrored:
            return .downMirrored
        case .leftMirrored:
            return .leftMirrored
        case .rightMirrored:
            return .rightMirrored
        @unknown default:
            return .up
        }
    }
}
