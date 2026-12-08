import SwiftUI

@main
struct PDFStudioApp: App {
    @StateObject private var vm = MainViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView(vm: vm)
                .preferredColorScheme(vm.isDarkMode ? .dark : .light)
        }
    }
}

struct ContentView: View {
    @ObservedObject var vm: MainViewModel
    @State private var newProjectName: String = ""
    @State private var showNameError: Bool = false

    var body: some View {
        NavigationStack {
            TabView(selection: $vm.activeTab) {
                CreatePdfView(vm: vm)
                    .tabItem {
                        Label("PDF Yasash", systemImage: "photo.on.rectangle")
                    }
                    .tag(MainTab.create)

                CompressPdfView(vm: vm)
                    .tabItem {
                        Label("Siqish", systemImage: "arrow.down.right.and.arrow.up.left")
                    }
                    .tag(MainTab.compress)

                ProjectsView(vm: vm)
                    .tabItem {
                        Label("Loyihalar (\(vm.projects.count))", systemImage: "folder")
                    }
                    .tag(MainTab.projects)
            }
            .navigationTitle("PDF Studio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        vm.toggleDarkMode()
                    } label: {
                        Image(systemName: vm.isDarkMode ? "sun.max.fill" : "moon.fill")
                    }
                }
            }
        }
        .sheet(isPresented: $vm.showCamera) {
            CameraPicker { img in vm.addCapturedImage(img) }
        }
        .sheet(isPresented: $vm.showGallery) {
            GalleryPicker { imgs in vm.addGalleryImages(imgs) }
        }
        .sheet(isPresented: $vm.showPdfPicker) {
            PdfDocumentPicker { url in vm.pickExternalPdf(url: url) }
        }
        .sheet(item: Binding(
            get: { vm.shareFileURL.map { IdentifiableURL(url: $0) } },
            set: { if $0 == nil { vm.shareFileURL = nil } }
        )) { item in
            ShareSheet(url: item.url)
        }
        .fullScreenCover(item: $vm.cropTargetPhoto) { photo in
            CropRotateView(
                photo: photo,
                onCancel: { vm.cropTargetPhoto = nil },
                onSave: { l, t, r, b, rot in vm.applyCropAndRotate(left: l, top: t, right: r, bottom: b, rotationDeg: rot) }
            )
        }
        .alert("Fayl nomini kiriting", isPresented: $vm.showNameDialog) {
            TextField("Masalan: Fizika konspekt", text: $newProjectName)
            Button("Bekor qilish", role: .cancel) {
                newProjectName = ""
                vm.pendingAction = .none
            }
            Button("Davom etish") {
                let trimmed = newProjectName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    vm.createProject(rawName: trimmed)
                    newProjectName = ""
                }
            }
        } message: {
            Text("Barcha rasmlar va PDF fayllar shu loyiha ichida saqlanadi. Takroriy nom avtomatik raqamlanadi (Fizika1).")
        }
        .alert("Asl PDF tayyor!", isPresented: Binding(
            get: { vm.pdfReadyProject != nil },
            set: { if !$0 { vm.pdfReadyProject = nil } }
        )) {
            Button("2-sahifada siqish") {
                if let p = vm.pdfReadyProject { vm.sendProjectToCompress(p) }
            }
            Button("Saqlash / Ulashish") {
                if let path = vm.pdfReadyProject?.originalPdfPath {
                    vm.shareFileURL = URL(fileURLWithPath: path)
                }
                vm.pdfReadyProject = nil
            }
            Button("Yopish", role: .cancel) { vm.pdfReadyProject = nil }
        } message: {
            if let p = vm.pdfReadyProject {
                Text("«\(p.name)» loyihasi uchun \(p.originalPdfPages) sahifalik PDF saqlandi (\(formatFileSize(p.originalPdfSizeBytes))).")
            }
        }
        .overlay(alignment: .top) {
            if let msg = vm.toastMessage {
                HStack(spacing: 10) {
                    Text(msg).font(.caption.weight(.medium)).foregroundColor(.white)
                    if vm.deletedPhotoForUndo != nil {
                        Button("Bekor qilish") { vm.undoDeletePhoto() }
                            .font(.caption.bold())
                            .foregroundColor(.blue)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.black.opacity(0.85))
                .cornerRadius(12)
                .padding(.top, 8)
                .onTapGesture {
                    vm.toastMessage = nil
                    vm.deletedPhotoForUndo = nil
                }
            }
        }
    }
}

private struct IdentifiableURL: Identifiable {
    let id = UUID()
    let url: URL
}
