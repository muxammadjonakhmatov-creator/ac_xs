import SwiftUI

struct ProjectsView: View {
    @ObservedObject var vm: MainViewModel
    @State private var projectToDelete: PdfProject?

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                HStack {
                    VStack(alignment: .leading) {
                        Text("Saqlangan loyihalar").font(.headline)
                        Text("Rasmlar, Asl PDF va Siqilgan PDF shu yerda saqlanadi")
                            .font(.caption).foregroundColor(.secondary)
                    }
                    Spacer()
                    Button {
                        vm.activeTab = .create
                        vm.openNewProjectDialog()
                    } label: {
                        Label("Yangi", systemImage: "plus")
                            .font(.caption.bold())
                    }
                    .buttonStyle(.borderedProminent)
                }

                if vm.projects.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "folder")
                            .font(.system(size: 40))
                            .foregroundColor(.secondary)
                        Text("Hozircha loyihalar yo‘q").font(.subheadline.bold())
                        Text("«Rasmlardan PDF» bo‘limida yangi loyiha yarating.")
                            .font(.caption).foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(32)
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(20)
                } else {
                    ForEach(vm.projects) { proj in
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(proj.name).font(.subheadline.bold())
                                    Text("\(proj.photoCount) ta rasm")
                                        .font(.caption).foregroundColor(.secondary)
                                }
                                Spacer()
                                Button(role: .destructive) {
                                    projectToDelete = proj
                                } label: {
                                    Image(systemName: "trash")
                                }
                            }

                            HStack(spacing: 6) {
                                if proj.originalPdfPath != nil {
                                    Text("Asl: \(formatFileSize(proj.originalPdfSizeBytes))")
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 8).padding(.vertical, 4)
                                        .background(Color.blue.opacity(0.15))
                                        .foregroundColor(.blue)
                                        .cornerRadius(6)
                                }
                                if proj.compressedPdfPath != nil {
                                    Text("Siqilgan: \(formatFileSize(proj.compressedPdfSizeBytes))")
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 8).padding(.vertical, 4)
                                        .background(Color.green.opacity(0.15))
                                        .foregroundColor(.green)
                                        .cornerRadius(6)
                                }
                            }

                            HStack(spacing: 8) {
                                Button("Rasmlar") { vm.openProject(proj.id) }
                                    .buttonStyle(.bordered)
                                    .frame(maxWidth: .infinity)

                                if let origPath = proj.originalPdfPath {
                                    Button("Siqish") { vm.sendProjectToCompress(proj) }
                                        .buttonStyle(.borderedProminent)
                                        .frame(maxWidth: .infinity)

                                    Button {
                                        vm.shareFileURL = URL(fileURLWithPath: origPath)
                                    } label: {
                                        Image(systemName: "square.and.arrow.up")
                                    }
                                    .buttonStyle(.bordered)
                                }

                                if let compPath = proj.compressedPdfPath {
                                    Button {
                                        vm.shareFileURL = URL(fileURLWithPath: compPath)
                                    } label: {
                                        Image(systemName: "arrow.down.doc.fill")
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(.green)
                                }
                            }
                        }
                        .padding()
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(16)
                    }
                }
            }
            .padding()
        }
        .alert("Loyihani o‘chirish", isPresented: Binding(
            get: { projectToDelete != nil },
            set: { if !$0 { projectToDelete = nil } }
        )) {
            Button("Bekor qilish", role: .cancel) { projectToDelete = nil }
            Button("Ha, o‘chirish", role: .destructive) {
                if let p = projectToDelete { vm.deleteProject(p.id) }
                projectToDelete = nil
            }
        } message: {
            Text("«\(projectToDelete?.name ?? "")» loyihasi va uning ichidagi barcha fayllar o‘chiriladi.")
        }
    }
}
