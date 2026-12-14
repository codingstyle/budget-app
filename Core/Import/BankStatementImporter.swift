import Foundation

enum BankStatementImporter {
    static func parse(data: Data) throws -> StatementPayload {
        if isPDF(data) {
            return try parsePDF(data)
        }
        let cells = try SpreadsheetLoader.firstSheetCells(from: data)
        let grid = XLSXWorkbook.grid(from: cells)
        if CreditAgricoleImporter.matches(grid) {
            return try CreditAgricoleImporter.parse(grid: grid)
        }
        if BNPParibasImporter.matches(grid) {
            return try BNPParibasImporter.parse(grid: grid)
        }
        throw AppError.invalidSpreadsheet
    }

    private static func isPDF(_ data: Data) -> Bool {
        data.starts(with: Data("%PDF".utf8))
    }

    private static func parsePDF(_ data: Data) throws -> StatementPayload {
        let pages = try PDFTextExtractor.pages(from: data)
        if LCLImporter.matches(pages) {
            return try LCLImporter.parse(pages: pages)
        }
        throw AppError.invalidSpreadsheet
    }
}
