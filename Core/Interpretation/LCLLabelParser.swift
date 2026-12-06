import Foundation

enum LCLLabelParser {
    private static let feePrefixes = ["COTISATION ", "FORFAIT ", "FRAIS DE ", "ASSURANCE MOYEN DE PAIEMENT"]

    static func matches(_ normalized: String) -> Bool {
        normalized.hasPrefix("CB ")
            || normalized.hasPrefix("VIR INST ")
            || normalized.hasPrefix("VIR.PERMANENT")
            || normalized.hasPrefix("PRLV SEPA")
            || normalized.contains("REF.CLIENT:")
            || feePrefixes.contains { normalized.hasPrefix($0) }
    }

    static func parse(normalized: String, originalLabel: String, amount: Decimal?) -> ParsedLabel {
        let sections = split(normalized)
        let head = sections.head
        let paymentType = paymentType(for: head, amount: amount)
        var name = stripPrefix(head)
        var place = ""
        var cardCountry = ""
        var originalCurrencyAmount = ""
        var cardLastFour = ""
        var valueDate: Date?

        switch paymentType {
        case .cardPayment:
            if let card = parseCardPayment(name) {
                name = card.merchant
                place = card.place
                valueDate = FrenchDateParsing.parseLabelDate(token: card.date)
                if let foreign = card.foreignAmount, foreign.currency != "EUR" {
                    cardCountry = foreign.currency
                    originalCurrencyAmount = foreign.amount
                }
            }
        case .atmWithdrawal:
            place = head.firstMatch(of: #/^CB RETRAIT DU \d{2}/\d{2}(?: (.+))?$/#)
                .flatMap { $0.output.1.map(String.init) } ?? ""
            name = "RETRAIT DISTRIBUTEUR"
        case .directDebit:
            name = name.replacing(#/\s*-\s*MANDAT$/#, with: "")
        case .bankFee:
            if let match = head.firstMatch(of: #/CARTE (\d{4})\b/#) {
                cardLastFour = String(match.output.1)
            }
        default:
            break
        }

        let motif = cleanedMotif(sections.fields["LIBELLE"] ?? "")
        let rawReference = sections.fields["REF.CLIENT"] ?? ""
        let reference = rawReference == "NOTPROVIDED" ? "" : rawReference
        let emetteur = paymentType.isTransfer && (amount ?? 0) > 0 ? name : ""
        let displayLabel = paymentType.isTransfer && motif.isEmpty == false ? motif : name

        return ParsedLabel(
            paymentType: paymentType,
            merchant: name,
            displayLabel: displayLabel,
            valueDate: valueDate,
            place: place,
            cardLastFour: cardLastFour,
            cardFirstFour: "",
            cardCountry: cardCountry,
            originalCurrencyAmount: originalCurrencyAmount,
            motif: motif,
            reference: reference,
            emetteur: emetteur,
            normalizedKey: learningKey(from: normalized),
            matchedRule: false
        )
    }

    static func learningKey(from normalized: String) -> String {
        let head = split(normalized).head
        guard head.hasPrefix("CB "), let card = parseCardPayment(stripPrefix(head)) else {
            return head
        }
        return "CB \(card.merchant)"
    }

    private struct Sections {
        var head: String
        var fields: [String: String]
    }

    private static func split(_ text: String) -> Sections {
        let pattern = #/(LIBELLE|REF\.CLIENT|NATURE DU PAIEMENT|ID\.CREANCIER|REF\.MANDAT|CREANCIER INITIAL)\s*:/#
        let matches = text.matches(of: pattern)
        guard let first = matches.first else {
            return Sections(head: text.trimmingCharacters(in: .whitespaces), fields: [:])
        }
        var fields: [String: String] = [:]
        for (index, match) in matches.enumerated() {
            let end = index + 1 < matches.count ? matches[index + 1].range.lowerBound : text.endIndex
            let value = text[match.range.upperBound..<end].trimmingCharacters(in: .whitespaces)
            if value.isEmpty == false, fields[String(match.output.1)] == nil {
                fields[String(match.output.1)] = value
            }
        }
        return Sections(
            head: text[..<first.range.lowerBound].trimmingCharacters(in: .whitespaces),
            fields: fields
        )
    }

    private static func paymentType(for head: String, amount: Decimal?) -> PaymentType {
        if head.hasPrefix("CB RETRAIT") { return .atmWithdrawal }
        if head.hasPrefix("CB ") { return .cardPayment }
        if head.hasPrefix("VIR INST") {
            guard let amount else { return .transfer }
            return amount < 0 ? .instantTransferOut : .instantTransferIn
        }
        if head.hasPrefix("VIR") { return .transfer }
        if head.hasPrefix("PRLV") { return .directDebit }
        if feePrefixes.contains(where: { head.hasPrefix($0) }) { return .bankFee }
        return .unknown
    }

    private static let prefixes = ["CB ", "VIR INST ", "VIR.PERMANENT ", "VIREMENT ", "PRLV SEPA "]

    private static func stripPrefix(_ text: String) -> String {
        guard let prefix = prefixes.first(where: { text.hasPrefix($0) }) else { return text }
        return String(text.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
    }

    private static func parseCardPayment(_ text: String) -> (
        merchant: String,
        date: String,
        place: String,
        foreignAmount: (currency: String, amount: String)?
    )? {
        let pattern = #/^(.+?) (\d{2}/\d{2}/\d{2})(?: (.+))?$/#
        guard let match = text.firstMatch(of: pattern) else { return nil }
        var place = ""
        var foreignAmount: (currency: String, amount: String)?
        if let tail = match.output.3 {
            let tailPattern = #/^(.*?)\s*([A-Z]{3}) (\d[\d ]*,\d{2})$/#
            if let tailMatch = String(tail).firstMatch(of: tailPattern) {
                place = String(tailMatch.output.1).trimmingCharacters(in: .whitespaces)
                foreignAmount = (String(tailMatch.output.2), String(tailMatch.output.3))
            } else if tail != "CREDIT" {
                place = String(tail)
            }
        }
        return (String(match.output.1), String(match.output.2), place, foreignAmount)
    }


    private static func cleanedMotif(_ motif: String) -> String {
        guard motif.hasPrefix("NOTPROVID") == false else { return "" }
        guard motif.firstMatch(of: #/^WERO [0-9A-F]{32}\b/#) == nil else { return "WERO" }
        return motif
    }
}
