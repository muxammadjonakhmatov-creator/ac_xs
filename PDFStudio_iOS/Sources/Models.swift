import Foundation

enum MainTab: Hashable {
    case create, compress, projects
}

enum PageFormat: String, Codable, CaseIterable, Identifiable {
    case original = "Asl o‘lcham"
    case a4 = "A4"
    var id: String { rawValue }
}

enum CompressionPreset: String, Codable, CaseIterable, Identifiable {
    case high, balanced, max
    var id: String { rawValue }

    var title: String {
        switch self {
        case .high: return "Yuqori sifat"
        case .balanced: return "Muvozanatli"
        case .max: return "Maksimal siqish"
        }
    }

    var subtitle: String {
        switch self {
        case .high: return "1400 px · JPEG 72%. Mayda matn va chizmalar tiniq qoladi."
        case .balanced: return "1050 px · JPEG 52%. O‘qishga qulay, hajmi 6–8x kichrayadi."
        case .max: return "760 px · JPEG 32%. 50–150 MB faylni ~3–6 MB gacha tushiradi."
        }
    }

    var maxDimensionPx: CGFloat {
        switch self {
        case .high: return 1400
        case .balanced: return 1050
        case .max: return 760
        }
    }

    var jpegQuality: CGFloat {
        switch self {
        case .high: return 0.72
        case .balanced: return 0.52
        case .max: return 0.32
        }
    }

    var estimatedRatio: Double {
        switch self {
        case .high: return 0.35
        case .balanced: return 0.15
        case .max: return 0.07
        }
    }
}

struct PhotoItem: Codable, Identifiable, Equatable {
    let id: String
    let projectId: String
    var orderIndex: Int
    var filePath: String
    var thumbPath: String
    var name: String
    var sizeBytes: Int64
}

struct PdfProject: Codable, Identifiable, Equatable {
    let id: String
    var name: String
    var createdAt: Date
    var updatedAt: Date
    var pageFormat: PageFormat = .original
    var photoCount: Int = 0
    var originalPdfPath: String?
    var originalPdfSizeBytes: Int64 = 0
    var originalPdfPages: Int = 0
    var compressedPdfPath: String?
    var compressedPdfSizeBytes: Int64 = 0
}

struct CompressTarget: Identifiable, Equatable {
    let id = UUID().uuidString
    let projectId: String?
    let name: String
    let pdfPath: String
    let pageCount: Int
    let originalSizeBytes: Int64
}

enum ProjectNameResolver {
    static func resolveUniqueName(rawName: String, existingNames: [String]) -> (finalName: String, wasRenamed: Bool) {
        let base = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let existingLower = Set(existingNames.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        if !existingLower.contains(base.lowercased()) {
            return (base, false)
        }
        var counter = 1
        while existingLower.contains("\(base)\(counter)".lowercased()) {
            counter += 1
        }
        return ("\(base)\(counter)", true)
    }
}

func formatFileSize(_ bytes: Int64) -> String {
    if bytes <= 0 { return "0 KB" }
    let kb = Double(bytes) / 1024.0
    if kb < 1024.0 { return "\(max(1, Int(kb))) KB" }
    let mb = kb / 1024.0
    return String(format: "%.1f MB", mb)
}
