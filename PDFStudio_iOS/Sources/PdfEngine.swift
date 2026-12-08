import Foundation
import UIKit
import PDFKit

enum PdfEngine {

    static func buildPdfFromPhotos(
        photos: [PhotoItem],
        outputURL: URL,
        pageFormat: PageFormat,
        onProgress: @escaping @Sendable (Int, Int) -> Void
    ) async throws -> URL {
        try await Task.detached(priority: .userInitiated) {
            try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let total = photos.count
            let outDoc = PDFDocument()

            for (index, item) in photos.enumerated() {
                onProgress(index + 1, total)
                autoreleasepool {
                    guard let image = UIImage(contentsOfFile: item.filePath) else { return }
                    let finalImage: UIImage
                    if pageFormat == .a4 {
                        let a4Size = CGSize(width: 595, height: 842)
                        let renderer = UIGraphicsImageRenderer(size: a4Size)
                        finalImage = renderer.image { ctx in
                            UIColor.white.setFill()
                            ctx.fill(CGRect(origin: .zero, size: a4Size))
                            let scale = min(a4Size.width / image.size.width, a4Size.height / image.size.height)
                            let drawW = image.size.width * scale
                            let drawH = image.size.height * scale
                            let rect = CGRect(
                                x: (a4Size.width - drawW) / 2,
                                y: (a4Size.height - drawH) / 2,
                                width: drawW,
                                height: drawH
                            )
                            image.draw(in: rect)
                        }
                    } else {
                        finalImage = image
                    }

                    if let jpgData = finalImage.jpegData(compressionQuality: 0.82),
                       let jpgImage = UIImage(data: jpgData),
                       let page = PDFPage(image: jpgImage) {
                        outDoc.insert(page, at: outDoc.pageCount)
                    }
                }
            }

            guard outDoc.write(to: outputURL) else {
                throw NSError(domain: "PdfEngine", code: 1, userInfo: [NSLocalizedDescriptionKey: "PDF saqlab bo‘lmadi"])
            }
            return outputURL
        }.value
    }

    static func getPdfPageCount(url: URL) -> Int {
        PDFDocument(url: url)?.pageCount ?? 0
    }

    static func compressPdf(
        inputURL: URL,
        outputURL: URL,
        preset: CompressionPreset,
        onProgress: @escaping @Sendable (Int, Int) -> Void
    ) async throws -> URL {
        try await Task.detached(priority: .userInitiated) {
            try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            guard let srcDoc = PDFDocument(url: inputURL) else {
                throw NSError(domain: "PdfEngine", code: 2, userInfo: [NSLocalizedDescriptionKey: "PDF ochilmadi"])
            }

            let total = srcDoc.pageCount
            let outDoc = PDFDocument()

            for i in 0..<total {
                onProgress(i + 1, total)
                autoreleasepool {
                    guard let page = srcDoc.page(at: i) else { return }
                    let bounds = page.bounds(for: .mediaBox)
                    let maxSrc = max(bounds.width, bounds.height)
                    let scale = min(preset.maxDimensionPx / max(maxSrc, 1), 1.5)
                    let targetSize = CGSize(
                        width: max(180, (bounds.width * scale).rounded()),
                        height: max(180, (bounds.height * scale).rounded())
                    )

                    let format = UIGraphicsImageRendererFormat()
                    format.scale = 1.0
                    let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
                    let renderedImage = renderer.image { ctx in
                        UIColor.white.setFill()
                        ctx.fill(CGRect(origin: .zero, size: targetSize))
                        ctx.cgContext.translateBy(x: 0, y: targetSize.height)
                        ctx.cgContext.scaleBy(x: scale, y: -scale)
                        page.draw(with: .mediaBox, to: ctx.cgContext)
                    }

                    if let jpgData = renderedImage.jpegData(compressionQuality: preset.jpegQuality),
                       let jpgImage = UIImage(data: jpgData),
                       let outPage = PDFPage(image: jpgImage) {
                        outDoc.insert(outPage, at: outDoc.pageCount)
                    }
                }
            }

            guard outDoc.write(to: outputURL) else {
                throw NSError(domain: "PdfEngine", code: 3, userInfo: [NSLocalizedDescriptionKey: "Siqilgan PDF saqlanmadi"])
            }
            return outputURL
        }.value
    }
}
