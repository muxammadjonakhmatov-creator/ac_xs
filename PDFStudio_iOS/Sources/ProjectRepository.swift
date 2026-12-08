import Foundation
import UIKit

final class ProjectRepository {
    static let shared = ProjectRepository()
    private let fm = FileManager.default

    private var documentsDir: URL {
        fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private var projectsRootDir: URL {
        let dir = documentsDir.appendingPathComponent("projects", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private var indexURL: URL {
        documentsDir.appendingPathComponent("projects_index.json")
    }

    func getProjectDir(_ projectId: String) -> URL {
        let dir = projectsRootDir.appendingPathComponent(projectId, isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func loadProjects() -> [PdfProject] {
        guard let data = try? Data(contentsOf: indexURL),
              let decoded = try? JSONDecoder().decode([PdfProject].self, from: data) else {
            return []
        }
        return decoded.sorted { $0.updatedAt > $1.updatedAt }
    }

    func saveProjects(_ projects: [PdfProject]) {
        if let data = try? JSONEncoder().encode(projects) {
            try? data.write(to: indexURL, options: .atomic)
        }
    }

    func loadPhotos(projectId: String) -> [PhotoItem] {
        let url = getProjectDir(projectId).appendingPathComponent("photos.json")
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([PhotoItem].self, from: data) else {
            return []
        }
        return decoded.filter { fm.fileExists(atPath: $0.filePath) }.sorted { $0.orderIndex < $1.orderIndex }
    }

    func savePhotos(projectId: String, photos: [PhotoItem]) {
        let url = getProjectDir(projectId).appendingPathComponent("photos.json")
        let normalized = photos.enumerated().map { idx, p in
            var copy = p
            copy.orderIndex = idx
            return copy
        }
        if let data = try? JSONEncoder().encode(normalized) {
            try? data.write(to: url, options: .atomic)
        }
    }

    func saveImage(_ image: UIImage, projectId: String, name: String, orderIndex: Int) -> PhotoItem? {
        let fixed = normalizedOrientationImage(image)
        let scaled = resizeImage(fixed, maxDimension: 1800)
        let thumb = resizeImage(scaled, maxDimension: 360)

        let dir = getProjectDir(projectId)
        let photoId = "ph_\(UUID().uuidString.prefix(8))"
        let fullURL = dir.appendingPathComponent("\(photoId).jpg")
        let thumbURL = dir.appendingPathComponent("\(photoId)_thumb.jpg")

        guard let fullData = scaled.jpegData(compressionQuality: 0.86),
              let thumbData = thumb.jpegData(compressionQuality: 0.74) else {
            return nil
        }

        do {
            try fullData.write(to: fullURL, options: .atomic)
            try thumbData.write(to: thumbURL, options: .atomic)
            return PhotoItem(
                id: photoId,
                projectId: projectId,
                orderIndex: orderIndex,
                filePath: fullURL.path,
                thumbPath: thumbURL.path,
                name: name,
                sizeBytes: Int64(fullData.count)
            )
        } catch {
            return nil
        }
    }

    func cropAndRotatePhoto(
        _ photo: PhotoItem,
        leftNorm: CGFloat,
        topNorm: CGFloat,
        rightNorm: CGFloat,
        bottomNorm: CGFloat,
        rotationDeg: Int
    ) -> PhotoItem? {
        guard let orig = UIImage(contentsOfFile: photo.filePath) else { return nil }
        let rotated = rotateImage(orig, degrees: rotationDeg)
        guard let cg = rotated.cgImage else { return nil }

        let w = CGFloat(cg.width)
        let h = CGFloat(cg.height)
        let sx = max(0, min(0.9, leftNorm)) * w
        let sy = max(0, min(0.9, topNorm)) * h
        let ex = max(leftNorm + 0.05, min(1.0, rightNorm)) * w
        let ey = max(topNorm + 0.05, min(1.0, bottomNorm)) * h
        let cropRect = CGRect(x: sx, y: sy, width: max(20, ex - sx), height: max(20, ey - sy))

        guard let croppedCg = cg.cropping(to: cropRect) else { return nil }
        let croppedImg = UIImage(cgImage: croppedCg)
        let thumbImg = resizeImage(croppedImg, maxDimension: 360)

        guard let fullData = croppedImg.jpegData(compressionQuality: 0.88),
              let thumbData = thumbImg.jpegData(compressionQuality: 0.74) else {
            return nil
        }

        do {
            try fullData.write(to: URL(fileURLWithPath: photo.filePath), options: .atomic)
            try thumbData.write(to: URL(fileURLWithPath: photo.thumbPath), options: .atomic)
            var updated = photo
            updated.sizeBytes = Int64(fullData.count)
            return updated
        } catch {
            return nil
        }
    }

    func deleteProjectFiles(_ projectId: String) {
        try? fm.removeItem(at: getProjectDir(projectId))
    }

    private func normalizedOrientationImage(_ image: UIImage) -> UIImage {
        if image.imageOrientation == .up { return image }
        let renderer = UIGraphicsImageRenderer(size: image.size)
        return renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: image.size)) }
    }

    private func resizeImage(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let maxSide = max(image.size.width, image.size.height)
        guard maxSide > maxDimension else { return image }
        let scale = maxDimension / maxSide
        let newSize = CGSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    private func rotateImage(_ image: UIImage, degrees: Int) -> UIImage {
        let normDeg = ((degrees % 360) + 360) % 360
        if normDeg == 0 { return image }
        let rad = CGFloat(normDeg) * .pi / 180
        let swap = normDeg == 90 || normDeg == 270
        let newSize = swap ? CGSize(width: image.size.height, height: image.size.width) : image.size
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        return UIGraphicsImageRenderer(size: newSize, format: format).image { ctx in
            ctx.cgContext.translateBy(x: newSize.width / 2, y: newSize.height / 2)
            ctx.cgContext.rotate(by: rad)
            image.draw(in: CGRect(x: -image.size.width / 2, y: -image.size.height / 2, width: image.size.width, height: image.size.height))
        }
    }
}
