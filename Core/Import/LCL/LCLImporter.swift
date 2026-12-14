import Foundation

enum LCLImporter {
    private enum Layout {
        static let creditColumnMinX: CGFloat = 0.85
        static let labelMinX: CGFloat = 0.115
    }

    private struct Period {
        let startMonth: Int
        let startYear: Int
        let endYear: Int

        func year(forMonth month: Int) -> Int {
            month >= startMonth ? startYear : endYear
        }
    }

    private struct Amount {
        let value: Decimal
        let isCredit: Bool

        var signed: Decimal { isCredit ? value : -value }
    }

    private struct PartialOperation {
        let date: Date
        let valueDate: Date?
        var labelParts: [String]
        let amount: Amount
    }

    static func matches(_ pages: [PDFPageLayout]) -> Bool {
        guard let first = pages.first else { return false }
        let text = first.chunks.map(\.text).joined(separator: "\n").uppercased()
        return text.contains("RELEVE DE COMPTE")
            && (text.contains("CREDIT LYONNAIS") || text.contains("CRLYFRPP"))
    }

    static func parse(pages: [PDFPageLayout]) throws -> StatementPayload {
        let headerText = pages.first?.chunks.map(\.text).joined(separator: "\n") ?? ""
        guard let period = period(in: headerText),
              let accountNumber = accountNumber(in: headerText) else {
            throw AppError.invalidSpreadsheet
        }
        let lastFour = String(accountNumber.filter(\.isNumber).suffix(4))
        guard lastFour.count == 4 else {
            throw AppError.invalidSpreadsheet
        }

        var rows: [StatementOperationRow] = []
        var current: PartialOperation?
        var opening: Amount?
        var totals: [Decimal] = []
        var closing: Amount?
        var closingDate: Date?
        var isFinished = false

        func flush() {
            guard let operation = current else { return }
            rows.append(
                StatementOperationRow(
                    effectDate: operation.date,
                    valueDate: operation.valueDate,
                    originalLabel: operation.labelParts.joined(separator: " "),
                    amount: operation.amount.signed
                )
            )
            current = nil
        }

        pages: for page in pages {
            let pageRows = page.rows
            guard let headerIndex = pageRows.firstIndex(where: isTableHeader) else { continue }
            for row in pageRows[(headerIndex + 1)...] {
                if isFooter(row) { break }
                let rowText = row.map(\.text).joined(separator: " ").uppercased()

                if rowText.contains("ANCIEN SOLDE") {
                    flush()
                    opening = specialAmounts(in: row, width: page.width).first
                } else if rowText.contains("SOLDE INTERMEDIAIRE") {
                    flush()
                } else if rowText.hasPrefix("TOTAUX") || rowText.contains(" TOTAUX") {
                    flush()
                    totals = specialAmounts(in: row, width: page.width).map(\.value)
                } else if rowText.contains("SOLDE EN EUROS") {
                    flush()
                    closing = specialAmounts(in: row, width: page.width).first
                    closingDate = row.lazy.compactMap { parseDayMonthChunk($0.text) }.first
                        .flatMap { date(day: $0.day, month: $0.month, period: period) }
                    isFinished = true
                    break pages
                } else if let operation = operation(in: row, width: page.width, period: period) {
                    flush()
                    current = operation
                } else if current != nil {
                    let label = row
                        .filter { $0.minX >= page.width * Layout.labelMinX }
                        .map(\.text)
                        .joined(separator: " ")
                    if label.isEmpty == false {
                        current?.labelParts.append(label)
                    }
                }
            }
        }
        flush()

        guard isFinished, rows.isEmpty == false else {
            throw AppError.invalidSpreadsheet
        }
        try verifyTotals(rows: rows, opening: opening, totals: totals)

        return StatementPayload(
            bank: .lcl,
            accountLastFour: lastFour,
            accountNumber: accountNumber,
            balanceDate: closingDate,
            balance: closing?.signed,
            rows: rows
        )
    }

    private static func verifyTotals(
        rows: [StatementOperationRow],
        opening: Amount?,
        totals: [Decimal]
    ) throws {
        guard totals.count == 2 else { return }
        var debit = rows.filter { $0.amount < 0 }.reduce(Decimal.zero) { $0 - $1.amount }
        var credit = rows.filter { $0.amount > 0 }.reduce(Decimal.zero) { $0 + $1.amount }
        if let opening {
            if opening.isCredit {
                credit += opening.value
            } else {
                debit += opening.value
            }
        }
        guard debit == totals[0], credit == totals[1] else {
            throw AppError.importFailed(
                "Le relevé LCL n’a pas pu être lu correctement : les opérations lues "
                    + "(débit \(debit), crédit \(credit)) ne correspondent pas aux totaux du relevé "
                    + "(débit \(totals[0]), crédit \(totals[1])). Aucune opération n’a été importée."
            )
        }
    }

    private static func isTableHeader(_ row: [PDFTextChunk]) -> Bool {
        let text = row.map(\.text).joined(separator: " ")
        return text.contains("DATE") && text.contains("LIBELLE") && text.contains("VALEUR")
            && text.contains("DEBIT") && text.contains("CREDIT")
    }

    private static func isFooter(_ row: [PDFTextChunk]) -> Bool {
        row.contains { chunk in
            chunk.text.hasPrefix("Crédit Lyonnais-SA")
                || (chunk.text.hasPrefix("Page ") && chunk.text.contains("/"))
        }
    }

    private static func operation(
        in row: [PDFTextChunk],
        width: CGFloat,
        period: Period
    ) -> PartialOperation? {
        let pattern = #/^(\d{2})\.(\d{2}) (\d{2}\.\d{2}\.\d{2}) (\. )?(\d{1,3}(?: \d{3})*,\d{2})( \.)?$/#
        for chunk in row {
            guard let match = chunk.text.firstMatch(of: pattern),
                  let day = Int(match.output.1),
                  let month = Int(match.output.2),
                  let date = date(day: day, month: month, period: period),
                  let value = DecimalParsing.parse(String(match.output.5)) else {
                continue
            }
            let label = row
                .filter { $0.minX >= width * Layout.labelMinX && $0.minX != chunk.minX }
                .map(\.text)
                .joined(separator: " ")
            guard label.isEmpty == false else { return nil }
            let isCredit: Bool
            if match.output.4 != nil {
                isCredit = true
            } else if match.output.6 != nil {
                isCredit = false
            } else {
                isCredit = chunk.maxX > width * Layout.creditColumnMinX
            }
            return PartialOperation(
                date: date,
                valueDate: parseValueDate(String(match.output.3)),
                labelParts: [label],
                amount: Amount(value: abs(value), isCredit: isCredit)
            )
        }
        return nil
    }

    private static func specialAmounts(in row: [PDFTextChunk], width: CGFloat) -> [Amount] {
        let pattern = #/\d{1,3}(?: \d{3})*,\d{2}/#
        return row.flatMap { chunk -> [Amount] in
            let matches = chunk.text.matches(of: pattern)
            return matches.compactMap { match in
                guard let value = DecimalParsing.parse(String(chunk.text[match.range])) else { return nil }
                let isCredit = chunk.maxX > width * Layout.creditColumnMinX
                return Amount(value: abs(value), isCredit: isCredit)
            }
        }
    }

    private static func period(in text: String) -> Period? {
        let pattern = #/du (\d{2})\.(\d{2})\.(\d{4}) au (\d{2})\.(\d{2})\.(\d{4})/#
        guard let match = text.firstMatch(of: pattern),
              let startMonth = Int(match.output.2),
              let startYear = Int(match.output.3),
              let endYear = Int(match.output.6) else {
            return nil
        }
        return Period(startMonth: startMonth, startYear: startYear, endYear: endYear)
    }

    private static func accountNumber(in text: String) -> String? {
        let pattern = #/IBAN\s*:\s*(FR[0-9A-Z ]{20,34})/#
        guard let match = text.firstMatch(of: pattern) else { return nil }
        let iban = match.output.1.filter { $0 != " " }
        guard iban.count >= 25 else { return nil }
        return String(iban.dropFirst(14).prefix(11))
    }

    private static func parseDayMonthChunk(_ text: String) -> (day: Int, month: Int)? {
        let parts = text.split(separator: ".")
        guard parts.count == 2, parts.allSatisfy({ $0.count == 2 }),
              let day = Int(parts[0]), let month = Int(parts[1]),
              (1...31).contains(day), (1...12).contains(month) else {
            return nil
        }
        return (day, month)
    }

    private static func date(day: Int, month: Int, period: Period) -> Date? {
        FrenchDateParsing.parse("\(day)/\(month)/\(period.year(forMonth: month))")
    }

    private static func parseValueDate(_ text: String) -> Date? {
        FrenchDateParsing.parse(text.replacingOccurrences(of: ".", with: "/"))
    }
}
