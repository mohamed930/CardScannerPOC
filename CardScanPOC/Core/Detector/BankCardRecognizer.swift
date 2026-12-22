//
//  BankCardRecognizer.swift
//  CardScanPOC
//

import CoreImage
import ImageIO
import UIKit
import Vision

final class BankCardRecognizer {

    private struct RecognizedText {
        let candidates: [String]
        let boundingBox: CGRect
    }

    private struct RecognizedLine {
        var items: [RecognizedText]
        var boundingBox: CGRect
    }

    private struct TextLine {
        let primaryText: String
        let variants: [String]
        let boundingBox: CGRect
    }

    private let recognitionQueue = DispatchQueue(
        label: "com.cardscanner.bank-card-recognition",
        qos: .userInitiated
    )

    private let ciContext = CIContext()

    func recognize(
        image: UIImage,
        completion: @escaping (BankCard?) -> Void
    ) {
        recognitionQueue.async { [weak self] in
            guard let self,
                  let normalizedImage = self.makeNormalizedImage(from: image) else {
                completion(nil)
                return
            }

            let correctedCardImage = self.makeCorrectedCardImage(
                from: normalizedImage
            )
            let recognitionImage = correctedCardImage ?? normalizedImage
            var images = [recognitionImage]

            if let enhancedImage = self.makeEnhancedImage(
                from: recognitionImage
            ) {
                images.append(enhancedImage)
            }

            if let redChannelImage = self.makeRedChannelImage(
                from: recognitionImage
            ) {
                images.append(redChannelImage)
            }

            do {
                let recognitionPasses = try images.map {
                    try self.recognizeText(
                        in: $0,
                        orientation: .up
                    )
                }

                let linePasses = recognitionPasses.map {
                    Self.textLines(from: $0)
                }
                let primaryTexts = linePasses
                    .flatMap { $0 }
                    .map(\.primaryText)
                let numberCandidates = linePasses
                    .flatMap { $0 }
                    .flatMap(\.variants)
                let holderCandidates = linePasses
                    .flatMap { lines in
                        correctedCardImage == nil
                            ? lines
                            : lines.filter { $0.boundingBox.midY < 0.45 }
                    }
                    .flatMap(\.variants)

                completion(
                    Self.makeBankCard(
                        from: primaryTexts,
                        numberCandidates: numberCandidates,
                        holderCandidates: holderCandidates
                    )
                )
            } catch {
                completion(nil)
            }
        }
    }

    private func makeNormalizedImage(from image: UIImage) -> CGImage? {
        guard let cgImage = image.cgImage else { return nil }

        let orientedImage = CIImage(cgImage: cgImage).oriented(
            forExifOrientation: Int32(
                image.imageOrientation.cgImagePropertyOrientation.rawValue
            )
        )
        let extent = orientedImage.extent
        let normalizedImage = orientedImage.transformed(
            by: CGAffineTransform(
                translationX: -extent.minX,
                y: -extent.minY
            )
        )

        return ciContext.createCGImage(
            normalizedImage,
            from: normalizedImage.extent
        )
    }

    private func makeCorrectedCardImage(from image: CGImage) -> CGImage? {
        let request = VNDetectRectanglesRequest()
        request.maximumObservations = 5
        request.minimumConfidence = 0.45
        request.minimumSize = 0.15
        request.minimumAspectRatio = 0.5
        request.maximumAspectRatio = 0.8
        request.quadratureTolerance = 30

        let handler = VNImageRequestHandler(
            cgImage: image,
            orientation: .up,
            options: [:]
        )

        do {
            try handler.perform([request])
        } catch {
            return nil
        }

        guard let rectangle = request.results?.max(by: { lhs, rhs in
            rectangleScore(lhs) < rectangleScore(rhs)
        }) else {
            return nil
        }

        let width = CGFloat(image.width)
        let height = CGFloat(image.height)

        func vector(for point: CGPoint) -> CIVector {
            CIVector(
                x: point.x * width,
                y: point.y * height
            )
        }

        let correctedImage = CIImage(cgImage: image).applyingFilter(
            "CIPerspectiveCorrection",
            parameters: [
                "inputTopLeft": vector(for: rectangle.topLeft),
                "inputTopRight": vector(for: rectangle.topRight),
                "inputBottomLeft": vector(for: rectangle.bottomLeft),
                "inputBottomRight": vector(for: rectangle.bottomRight)
            ]
        )

        guard correctedImage.extent.width >= 300,
              correctedImage.extent.height >= 180 else {
            return nil
        }

        return ciContext.createCGImage(
            correctedImage,
            from: correctedImage.extent
        )
    }

    private func rectangleScore(_ rectangle: VNRectangleObservation) -> CGFloat {
        let area = rectangle.boundingBox.width * rectangle.boundingBox.height
        let detectedAspect = min(
            rectangle.boundingBox.width,
            rectangle.boundingBox.height
        ) / max(
            rectangle.boundingBox.width,
            rectangle.boundingBox.height
        )
        let expectedAspect = 1 / ScannerLayout.cardAspectRatio
        let aspectPenalty = abs(detectedAspect - expectedAspect)

        return area * CGFloat(rectangle.confidence) - aspectPenalty * 0.25
    }

    private func recognizeText(
        in image: CGImage,
        orientation: CGImagePropertyOrientation
    ) throws -> [RecognizedText] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        let supportedLanguages = try request.supportedRecognitionLanguages()
        let preferredLanguages = ["en-US", "ar-SA"]
        request.recognitionLanguages = preferredLanguages.filter(
            supportedLanguages.contains
        )
        request.customWords = ["MEEZA", "MIZA", "MEEZA CARD"]
        request.minimumTextHeight = 0.01

        let handler = VNImageRequestHandler(
            cgImage: image,
            orientation: orientation,
            options: [:]
        )

        try handler.perform([request])

        return (request.results ?? []).compactMap { observation in
            let candidates = observation
                .topCandidates(3)
                .map(\.string)

            guard !candidates.isEmpty else { return nil }

            return RecognizedText(
                candidates: candidates,
                boundingBox: observation.boundingBox
            )
        }
    }

    private func makeEnhancedImage(from image: CGImage) -> CGImage? {
        let source = CIImage(cgImage: image)
        let enhanced = source
            .applyingFilter(
                "CIColorControls",
                parameters: [
                    kCIInputSaturationKey: 0,
                    kCIInputContrastKey: 1.5,
                    kCIInputBrightnessKey: 0.03
                ]
            )
            .applyingFilter(
                "CISharpenLuminance",
                parameters: ["inputSharpness": 0.5]
            )

        return ciContext.createCGImage(enhanced, from: source.extent)
    }

    private func makeRedChannelImage(from image: CGImage) -> CGImage? {
        let source = CIImage(cgImage: image)
        let redVector = CIVector(x: 1, y: 0, z: 0, w: 0)
        let redChannel = source
            .applyingFilter(
                "CIColorMatrix",
                parameters: [
                    "inputRVector": redVector,
                    "inputGVector": redVector,
                    "inputBVector": redVector
                ]
            )
            .applyingFilter(
                "CIColorControls",
                parameters: [
                    kCIInputContrastKey: 1.8,
                    kCIInputBrightnessKey: 0.02
                ]
            )
            .applyingFilter(
                "CISharpenLuminance",
                parameters: ["inputSharpness": 0.6]
            )

        return ciContext.createCGImage(redChannel, from: source.extent)
    }

    private static func textLines(
        from texts: [RecognizedText]
    ) -> [TextLine] {
        groupedLines(from: texts).map { line in
            let items = line.items.sorted {
                $0.boundingBox.minX < $1.boundingBox.minX
            }
            let variants = lineVariants(from: items)

            return TextLine(
                primaryText: variants.first ?? "",
                variants: variants,
                boundingBox: line.boundingBox
            )
        }
    }

    private static func lineVariants(
        from items: [RecognizedText]
    ) -> [String] {
        items.reduce([""]) { variants, item in
            variants.flatMap { prefix in
                item.candidates.prefix(3).map { candidate in
                    [prefix, candidate]
                        .filter { !$0.isEmpty }
                        .joined(separator: " ")
                }
            }
            .prefix(81)
            .map { $0 }
        }
    }

    private static func groupedLines(
        from texts: [RecognizedText]
    ) -> [RecognizedLine] {
        let sortedTexts = texts.sorted { lhs, rhs in
            if abs(lhs.boundingBox.midY - rhs.boundingBox.midY) > 0.01 {
                return lhs.boundingBox.midY > rhs.boundingBox.midY
            }

            return lhs.boundingBox.minX < rhs.boundingBox.minX
        }

        var lines: [RecognizedLine] = []

        for text in sortedTexts {
            if let index = lines.firstIndex(where: {
                isOnSameLine(text.boundingBox, $0.boundingBox)
            }) {
                lines[index].items.append(text)
                lines[index].boundingBox = lines[index].boundingBox.union(
                    text.boundingBox
                )
            } else {
                lines.append(
                    RecognizedLine(
                        items: [text],
                        boundingBox: text.boundingBox
                    )
                )
            }
        }

        return lines.sorted {
            $0.boundingBox.midY > $1.boundingBox.midY
        }
    }

    private static func isOnSameLine(
        _ lhs: CGRect,
        _ rhs: CGRect
    ) -> Bool {
        let centerTolerance = max(lhs.height, rhs.height) * 0.75

        if abs(lhs.midY - rhs.midY) <= centerTolerance {
            return true
        }

        let overlap = min(lhs.maxY, rhs.maxY) - max(lhs.minY, rhs.minY)
        return overlap > min(lhs.height, rhs.height) * 0.35
    }

    /// Kept internal so the parser can be tested independently from Vision.
    static func makeBankCard(from texts: [String]) -> BankCard? {
        makeBankCard(
            from: texts,
            numberCandidates: texts,
            holderCandidates: texts
        )
    }

    private static func makeBankCard(
        from texts: [String],
        numberCandidates: [String],
        holderCandidates: [String]
    ) -> BankCard? {
        let cardNumber = findCardNumber(
            in: numberCandidates + texts
        )
        let expiryDate = findExpiryDate(in: texts)
        let cardHolder = findCardHolder(in: holderCandidates)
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
        let sources = texts + [texts.joined(separator: " ")]
        var occurrences: [String: Int] = [:]

        for source in sources {
            for candidate in panCandidates(in: source)
            where passesLuhn(candidate) {
                occurrences[candidate, default: 0] += 1
            }
        }

        guard let digits = occurrences.sorted(by: { lhs, rhs in
            if lhs.value != rhs.value {
                return lhs.value > rhs.value
            }

            let lhsDistance = abs(lhs.key.count - 16)
            let rhsDistance = abs(rhs.key.count - 16)

            if lhsDistance != rhsDistance {
                return lhsDistance < rhsDistance
            }

            return lhs.key < rhs.key
        }).first?.key else {
            return ""
        }

        return formatCardNumber(digits)
    }

    private static func panCandidates(in text: String) -> Set<String> {
        let rawTokens = text.split(whereSeparator: { $0.isWhitespace })
        var numericGroups: [[String]] = []
        var currentGroup: [String] = []

        for rawToken in rawTokens {
            if let token = normalizedNumericToken(String(rawToken)) {
                currentGroup.append(token)
            } else if !currentGroup.isEmpty {
                numericGroups.append(currentGroup)
                currentGroup = []
            }
        }

        if !currentGroup.isEmpty {
            numericGroups.append(currentGroup)
        }

        var candidates = Set<String>()

        for group in numericGroups {
            for start in group.indices {
                var digits = ""

                for token in group[start...] {
                    digits += token

                    if digits.count > 19 {
                        break
                    }

                    if (13...19).contains(digits.count) {
                        candidates.insert(digits)
                    }
                }
            }
        }

        return candidates
    }

    private static func normalizedNumericToken(_ token: String) -> String? {
        var result = ""
        var actualDigitCount = 0
        var containsUnmappedLetter = false

        for character in token.uppercased() {
            if let value = character.wholeNumberValue {
                result.append(String(value))
                actualDigitCount += 1
                continue
            }

            switch character {
            case "O", "Q", "D":
                result.append("0")
            case "I", "L", "|", "!":
                result.append("1")
            case "Z":
                result.append("2")
            case "S":
                result.append("5")
            case "G":
                result.append("6")
            case "T":
                result.append("7")
            case "B":
                result.append("8")
            default:
                if character.isLetter {
                    containsUnmappedLetter = true
                }
            }
        }

        guard actualDigitCount > 0,
              !containsUnmappedLetter,
              !result.isEmpty else {
            return nil
        }

        return result
    }

    private static func passesLuhn(_ digits: String) -> Bool {
        guard (13...19).contains(digits.count) else { return false }

        let values = digits.compactMap(\.wholeNumberValue)
        guard values.count == digits.count else { return false }

        let sum = values.enumerated().reduce(0) { partial, element in
            let (index, digit) = element
            let shouldDouble = index % 2 == values.count % 2

            if shouldDouble {
                let doubled = digit * 2
                return partial + (doubled > 9 ? doubled - 9 : doubled)
            }

            return partial + digit
        }

        return sum % 10 == 0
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
        let excludedWords: Set<String> = [
            "BANK", "BANL", "BANQUE", "CARD", "CREDIT", "DEBIT",
            "EGYPT", "MEEZA", "MISR", "MIZA", "MASTERCARD",
            "NATIONAL", "PREPAID", "THRU", "VALID", "VISA"
        ]
        let excludedFragments = [
            "DEVELOPMENT", "HOUSING", "البنك", "بنك", "مصر",
            "الإسكان", "التعمير"
        ]

        let candidates = texts.compactMap { text ->
            (name: String, score: Int)? in
            let cleaned = text
                .uppercased()
                .map { $0.isLetter || $0 == " " ? $0 : " " }
                .reduce(into: "") { result, character in
                    if character == " ", result.last == " " {
                        return
                    }
                    result.append(character)
                }
                .trimmingCharacters(in: .whitespacesAndNewlines)

            let words = cleaned.split(separator: " ").map(String.init)
            guard (2...5).contains(words.count),
                  cleaned.count >= 6,
                  words.allSatisfy({ $0.count >= 2 }),
                  words.allSatisfy({ !excludedWords.contains($0) }),
                  !excludedFragments.contains(where: cleaned.contains) else {
                return nil
            }

            let score = words.count * 20 + cleaned.count
            return (cleaned, score)
        }

        return candidates.max { $0.score < $1.score }?.name ?? ""
    }

    private static func findBrand(
        in texts: [String],
        cardNumber: String
    ) -> CardBrand {
        let text = texts.joined(separator: " ").lowercased()
        let digits = cardNumber.filter(\.isNumber)

        if text.contains("meeza")
            || text.contains("miza")
            || text.contains("ميزة")
            || digits.hasPrefix("5078") {
            return .meeza
        }

        if text.contains("visa") || digits.hasPrefix("4") {
            return .visa
        }

        if text.contains("mastercard")
            || digits.hasPrefix("2")
            || digits.hasPrefix("5") {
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
                    offsetBy: min(
                        4,
                        digits.distance(from: start, to: digits.endIndex)
                    )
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
