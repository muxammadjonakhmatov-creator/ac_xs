import Foundation
import SwiftUI
import UIKit

enum PendingInputAction {
    case none, camera, gallery
}

@MainActor
final class MainViewModel: ObservableObject {
    @Published var isDarkMode: Bool = UserDefaults.standard.bool(forKey: "pdf_studio_dark_mode")
    @Published var activeTab: MainTab = .create
    @Published var projects: [PdfProject] = []
    @Published var activeProjectId: String?
    @Published var photos: [PhotoItem] = []

    @Published var showNameDialog: Bool = false
    @Published var pendingAction: PendingInputAction = .none
    @Published var showCamera: Bool = false
    @Published var showGallery: Bool = false
    @Published var showPdfPicker: Bool = false

    @Published var cropTargetPhoto: PhotoItem?
    @Published var isBuildingPdf: Bool = false
    @Published var buildProgress: (Int, Int) = (0, 0)
    @Published var pdfReadyProject: PdfProject?

    @Published var compressTarget: CompressTarget?
    @Published var compressPreset: CompressionPreset = .balanced
    @Published var isCompressing: Bool = false
    @Published var compressProgress: (Int, Int) = (0, 0)
    @Published var compressedResultPath: String?
    @Published var compressedResultBytes: Int64 = 0

    @Published var shareFileURL: URL?
    @Published var toastMessage: String?
    @Published var deletedPhotoForUndo: (PhotoItem, Int)?

    private let repo = ProjectRepository.shared

    var activeProject: PdfProject? {
        projects.first { $0.id == activeProjectId }
    }

    init() {
        let loaded = repo.loadProjects()
        self.projects = loaded
        if let first = loaded.first {
            self.activeProjectId = first.id
            self.photos = repo.loadPhotos(projectId: first.id)
        }
    }

    func toggleDarkMode() {
        isDarkMode.toggle()
        UserDefaults.standard.set(isDarkMode, forKey: "pdf_studio_dark_mode")
    }

    func requestCamera() {
        if activeProject == nil {
            pendingAction = .camera
            showNameDialog = true
        } else {
            showCamera = true
        }
    }

    func requestGallery() {
        if activeProject == nil {
            pendingAction = .gallery
            showNameDialog = true
        } else {
            showGallery = true
        }
    }

    func openNewProjectDialog() {
        pendingAction = .none
        showNameDialog = true
    }

    func createProject(rawName: String) {
        let resolved = ProjectNameResolver.resolveUniqueName(rawName: rawName, existingNames: projects.map { $0.name })
        let now = Date()
        let newProj = PdfProject(
            id: "proj_\(UUID().uuidString.prefix(8))",
            name: resolved.finalName,
            createdAt: now,
            updatedAt: now
        )
        projects.insert(newProj, at: 0)
        repo.saveProjects(projects)
        activeProjectId = newProj.id
        photos = []
        showNameDialog = false

        toastMessage = resolved.wasRenamed
            ? "«\(rawName.trimmingCharacters(in: .whitespaces))» mavjudligi sababli «\(resolved.finalName)» yaratildi"
            : "«\(resolved.finalName)» loyihasi ochildi"

        let next = pendingAction
        pendingAction = .none
        if next == .camera { showCamera = true }
        else if next == .gallery { showGallery = true }
    }

    func openProject(_ id: String) {
        activeProjectId = id
        photos = repo.loadPhotos(projectId: id)
        activeTab = .create
    }

    func addCapturedImage(_ image: UIImage) {
        guard let proj = activeProject else { return }
        if let item = repo.saveImage(image, projectId: proj.id, name: "kamera_\(photos.count + 1).jpg", orderIndex: photos.count) {
            photos.append(item)
            repo.savePhotos(projectId: proj.id, photos: photos)
            updateProject(proj.id) { $0.photoCount = photos.count; $0.updatedAt = Date() }
        }
    }

    func addGalleryImages(_ images: [UIImage]) {
        guard let proj = activeProject, !images.isEmpty else { return }
        for img in images {
            if let item = repo.saveImage(img, projectId: proj.id, name: "rasm_\(photos.count + 1).jpg", orderIndex: photos.count) {
                photos.append(item)
            }
        }
        repo.savePhotos(projectId: proj.id, photos: photos)
        updateProject(proj.id) { $0.photoCount = photos.count; $0.updatedAt = Date() }
        toastMessage = "\(images.count) ta rasm qo‘shildi"
    }

    func setPageFormat(_ format: PageFormat) {
        guard let proj = activeProject else { return }
        updateProject(proj.id) { $0.pageFormat = format; $0.updatedAt = Date() }
    }

    func movePhoto(at index: Int, delta: Int) {
        guard let proj = activeProject else { return }
        let target = index + delta
        guard photos.indices.contains(index), photos.indices.contains(target) else { return }
        photos.swapAt(index, target)
        repo.savePhotos(projectId: proj.id, photos: photos)
    }

    func deletePhotoWithUndo(at index: Int) {
        guard let proj = activeProject, photos.indices.contains(index) else { return }
        let removed = photos.remove(at: index)
        repo.savePhotos(projectId: proj.id, photos: photos)
        updateProject(proj.id) { $0.photoCount = photos.count; $0.updatedAt = Date() }
        deletedPhotoForUndo = (removed, index)
        toastMessage = "«\(removed.name)» o‘chirildi"
    }

    func undoDeletePhoto() {
        guard let undo = deletedPhotoForUndo, let proj = activeProject else { return }
        let idx = min(max(0, undo.1), photos.count)
        photos.insert(undo.0, at: idx)
        repo.savePhotos(projectId: proj.id, photos: photos)
        updateProject(proj.id) { $0.photoCount = photos.count; $0.updatedAt = Date() }
        deletedPhotoForUndo = nil
        toastMessage = nil
    }

    func clearAllPhotos() {
        guard let proj = activeProject else { return }
        photos = []
        repo.savePhotos(projectId: proj.id, photos: [])
        updateProject(proj.id) { $0.photoCount = 0; $0.updatedAt = Date() }
        toastMessage = "Barcha rasmlar tozalandi"
    }

    func applyCropAndRotate(left: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat, rotationDeg: Int) {
        guard let target = cropTargetPhoto, let proj = activeProject else { return }
        if let updated = repo.cropAndRotatePhoto(target, leftNorm: left, topNorm: top, rightNorm: right, bottomNorm: bottom, rotationDeg: rotationDeg) {
            photos = photos.map { $0.id == updated.id ? updated : $0 }
            repo.savePhotos(projectId: proj.id, photos: photos)
            toastMessage = "Rasm saqlandi"
        }
        cropTargetPhoto = nil
    }

    func buildPdf() {
        guard let proj = activeProject, !photos.isEmpty else { return }
        isBuildingPdf = true
        buildProgress = (0, photos.count)
        let outURL = repo.getProjectDir(proj.id).appendingPathComponent("original.pdf")

        Task {
            do {
                let url = try await PdfEngine.buildPdfFromPhotos(
                    photos: photos,
                    outputURL: outURL,
                    pageFormat: proj.pageFormat
                ) { cur, total in
                    Task { @MainActor in self.buildProgress = (cur, total) }
                }
                let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int64) ?? 0
                updateProject(proj.id) {
                    $0.originalPdfPath = url.path
                    $0.originalPdfSizeBytes = size
                    $0.originalPdfPages = photos.count
                    $0.updatedAt = Date()
                }
                isBuildingPdf = false
                pdfReadyProject = activeProject
            } catch {
                isBuildingPdf = false
                toastMessage = "PDF yaratishda xatolik"
            }
        }
    }

    func sendProjectToCompress(_ proj: PdfProject) {
        guard let path = proj.originalPdfPath else { return }
        pdfReadyProject = nil
        activeTab = .compress
        compressTarget = CompressTarget(
            projectId: proj.id,
            name: "\(proj.name).pdf",
            pdfPath: path,
            pageCount: proj.originalPdfPages,
            originalSizeBytes: proj.originalPdfSizeBytes
        )
        compressedResultPath = nil
        compressedResultBytes = 0
    }

    func pickExternalPdf(url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("import_\(UUID().uuidString.prefix(6))_\(url.lastPathComponent)")
        do {
            if FileManager.default.fileExists(atPath: tempURL.path) {
                try FileManager.default.removeItem(at: tempURL)
            }
            try FileManager.default.copyItem(at: url, to: tempURL)
            let pages = max(1, PdfEngine.getPdfPageCount(url: tempURL))
            let size = (try? FileManager.default.attributesOfItem(atPath: tempURL.path)[.size] as? Int64) ?? 0
            compressTarget = CompressTarget(
                projectId: nil,
                name: url.lastPathComponent,
                pdfPath: tempURL.path,
                pageCount: pages,
                originalSizeBytes: size
            )
            compressedResultPath = nil
            compressedResultBytes = 0
        } catch {
            toastMessage = "PDF faylni ochib bo‘lmadi"
        }
    }

    func startCompression() {
        guard let target = compressTarget else { return }
        isCompressing = true
        compressProgress = (0, target.pageCount)
        compressedResultPath = nil

        let outURL: URL
        if let pid = target.projectId {
            outURL = repo.getProjectDir(pid).appendingPathComponent("compressed.pdf")
        } else {
            outURL = FileManager.default.temporaryDirectory.appendingPathComponent("compressed_\(UUID().uuidString.prefix(6)).pdf")
        }

        Task {
            do {
                let url = try await PdfEngine.compressPdf(
                    inputURL: URL(fileURLWithPath: target.pdfPath),
                    outputURL: outURL,
                    preset: compressPreset
                ) { cur, total in
                    Task { @MainActor in self.compressProgress = (cur, total) }
                }
                let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int64) ?? 0
                if let pid = target.projectId {
                    updateProject(pid) {
                        $0.compressedPdfPath = url.path
                        $0.compressedPdfSizeBytes = size
                        $0.updatedAt = Date()
                    }
                }
                isCompressing = false
                compressedResultPath = url.path
                compressedResultBytes = size
            } catch {
                isCompressing = false
                toastMessage = "Siqishda xatolik yuz berdi"
            }
        }
    }

    func deleteProject(_ id: String) {
        repo.deleteProjectFiles(id)
        projects.removeAll { $0.id == id }
        repo.saveProjects(projects)
        if activeProjectId == id {
            activeProjectId = projects.first?.id
            photos = activeProjectId.map { repo.loadPhotos(projectId: $0) } ?? []
        }
        toastMessage = "Loyiha o‘chirildi"
    }

    private func updateProject(_ id: String, mutate: (inout PdfProject) -> Void) {
        guard let idx = projects.firstIndex(where: { $0.id == id }) else { return }
        mutate(&projects[idx])
        projects.sort { $0.updatedAt > $1.updatedAt }
        repo.saveProjects(projects)
    }
}
