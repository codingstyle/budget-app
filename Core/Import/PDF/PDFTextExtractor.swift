import CoreGraphics
import Foundation
import PDFKit

struct PDFTextChunk: Sendable {
    let text: String
    let minX: CGFloat
    let maxX: CGFloat
    let midY: CGFloat
}

struct PDFPageLayout: Sendable {
    let width: CGFloat
    let chunks: [PDFTextChunk]

    var rows: [[PDFTextChunk]] {
        var rows: [[PDFTextChunk]] = []
        var referenceY: CGFloat = 0
        for chunk in chunks {
            if let last = rows.indices.last, abs(chunk.midY - referenceY) <= PDFTextExtractor.rowTolerance {
                rows[last].append(chunk)
            } else {
                rows.append([chunk])
                referenceY = chunk.midY
            }
        }
        return rows.map { $0.sorted { $0.minX < $1.minX } }
    }
}

enum PDFTextExtractor {
    static let rowTolerance: CGFloat = 3
    private static let rightMarginRatio: CGFloat = 0.93

    static func pages(from data: Data) throws -> [PDFPageLayout] {
        guard let document = PDFDocument(data: data), document.pageCount > 0 else {
            throw AppError.invalidPDF
        }
        return (0..<document.pageCount).compactMap { index in
            document.page(at: index).map(layout(of:))
        }
    }

    private static func layout(of page: PDFPage) -> PDFPageLayout {
        let bounds = page.bounds(for: .mediaBox)
        let selections = page.selection(for: bounds)?.selectionsByLine() ?? []
        let chunks: [PDFTextChunk] = selections.compactMap { selection in
            guard let raw = selection.string else { return nil }
            let text = normalized(raw)
            guard text.isEmpty == false else { return nil }
            let rect = selection.bounds(for: page)
            let isVertical = text.count >= 4 && rect.height > rect.width * 2
            guard isVertical == false, rect.minX < bounds.width * rightMarginRatio else { return nil }
            return PDFTextChunk(text: text, minX: rect.minX, maxX: rect.maxX, midY: rect.midY)
        }
        return PDFPageLayout(width: bounds.width, chunks: chunks.sorted { $0.midY > $1.midY })
    }

    private static func normalized(_ raw: String) -> String {
        raw
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .replacingOccurrences(of: "\u{202F}", with: " ")
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }
}
