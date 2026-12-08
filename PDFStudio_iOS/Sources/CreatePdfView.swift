import SwiftUI

struct CreatePdfView: View {
    @ObservedObject var vm: MainViewModel
    @State private var showClearConfirm = false

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(spacing: 12) {
                    if let proj = vm.activeProject {
                        HStack {
                            HStack(spacing: 8) {
                                Circle().fill(Color.blue).frame(width: 8, height: 8)
                                Text("Loyiha:")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Text(proj.name)
                                    .font(.subheadline.bold())
                            }
                            Spacer()
                            Button {
                                vm.openNewProjectDialog()
                            } label: {
                                Label("Yangi", systemImage: "plus")
                                    .font(.caption.weight(.semibold))
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding(12)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(14)
                    }

                    HStack(spacing: 10) {
                        Button { vm.requestCamera() } label: {
                            HStack {
                                Image(systemName: "camera.fill")
                                VStack(alignment: .leading) {
                                    Text("Kamera").font(.subheadline.weight(.semibold))
                                    Text("Rasmga olish").font(.caption2).opacity(0.85)
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: 54)
                        }
                        .buttonStyle(.borderedProminent)
                        .cornerRadius(14)

                        Button { vm.requestGallery() } label: {
                            HStack {
                                Image(systemName: "photo.on.rectangle.angled")
                                VStack(alignment: .leading) {
                                    Text("Xotiradan").font(.subheadline.weight(.semibold))
                                    Text("Yuklash").font(.caption2).foregroundColor(.secondary)
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: 54)
                        }
                        .buttonStyle(.bordered)
                        .cornerRadius(14)
                    }

                    HStack {
                        let totalBytes = vm.photos.reduce(Int64(0)) { $0 + $1.sizeBytes }
                        Text("\(vm.photos.count) ta rasm · ~\(formatFileSize(totalBytes))")
                            .font(.caption.weight(.semibold))
                        Spacer()

                        Picker("Format", selection: Binding(
                            get: { vm.activeProject?.pageFormat ?? .original },
                            set: { vm.setPageFormat($0) }
                        )) {
                            ForEach(PageFormat.allCases) { fmt in
                                Text(fmt.rawValue).tag(fmt)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 170)

                        if !vm.photos.isEmpty {
                            Button(role: .destructive) {
                                showClearConfirm = true
                            } label: {
                                Image(systemName: "trash")
                            }
                        }
                    }
                    .padding(12)
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(14)

                    if vm.photos.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "doc.richtext")
                                .font(.system(size: 42))
                                .foregroundColor(.secondary)
                            Text("Yangi loyiha boshlang")
                                .font(.headline)
                            Text("«Kamera» yoki «Xotiradan» tugmasini bosing — avval fayl nomini kiritasiz, so‘ng barcha rasmlar shu loyihada saqlanadi.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(32)
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(20)
                    } else {
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(Array(vm.photos.enumerated()), id: \.element.id) { idx, photo in
                                PhotoCardView(
                                    index: idx,
                                    total: vm.photos.count,
                                    photo: photo,
                                    onCrop: { vm.cropTargetPhoto = photo },
                                    onDelete: { vm.deletePhotoWithUndo(at: idx) },
                                    onMoveLeft: { vm.movePhoto(at: idx, delta: -1) },
                                    onMoveRight: { vm.movePhoto(at: idx, delta: 1) }
                                )
                            }
                        }
                        .padding(.bottom, 80)
                    }
                }
                .padding()
            }

            if !vm.photos.isEmpty {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(vm.photos.count) ta rasm").font(.subheadline.bold())
                        Text("Format: \(vm.activeProject?.pageFormat.rawValue ?? "Asl")")
                            .font(.caption2).foregroundColor(.secondary)
                    }
                    Spacer()
                    Button {
                        vm.buildPdf()
                    } label: {
                        if vm.isBuildingPdf {
                            Text("\(vm.buildProgress.0)/\(vm.buildProgress.1) yig‘ilmoqda...")
                        } else {
                            Label("PDF yaratish", systemImage: "doc.badge.plus")
                                .fontWeight(.semibold)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(vm.isBuildingPdf)
                }
                .padding(.horizontal)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial)
            }
        }
        .alert("Barcha rasmlarni o‘chirish", isPresented: $showClearConfirm) {
            Button("Bekor qilish", role: .cancel) {}
            Button("Ha, o‘chirish", role: .destructive) { vm.clearAllPhotos() }
        } message: {
            Text("Loyihadagi barcha \(vm.photos.count) ta rasm o‘chiriladi.")
        }
    }
}

private struct PhotoCardView: View {
    let index: Int
    let total: Int
    let photo: PhotoItem
    let onCrop: () -> Void
    let onDelete: () -> Void
    let onMoveLeft: () -> Void
    let onMoveRight: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                if let uiImg = UIImage(contentsOfFile: photo.thumbPath) {
                    Image(uiImage: uiImg)
                        .resizable()
                        .aspectRatio(0.75, contentMode: .fill)
                        .clipped()
                } else {
                    Color.gray.opacity(0.2).aspectRatio(0.75, contentMode: .fit)
                }

                HStack {
                    Text("\(index + 1)")
                        .font(.caption2.bold())
                        .foregroundColor(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.black.opacity(0.7))
                        .cornerRadius(6)
                    Spacer()
                    Button(action: onCrop) {
                        Image(systemName: "crop")
                            .font(.caption)
                            .padding(6)
                            .background(Color.white.opacity(0.9))
                            .foregroundColor(.black)
                            .cornerRadius(8)
                    }
                    Button(action: onDelete) {
                        Image(systemName: "xmark")
                            .font(.caption)
                            .padding(6)
                            .background(Color.white.opacity(0.9))
                            .foregroundColor(.red)
                            .cornerRadius(8)
                    }
                }
                .padding(6)
            }

            HStack {
                Text(photo.name)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                Spacer()
                Button(action: onMoveLeft) {
                    Image(systemName: "chevron.left").font(.caption2)
                }.disabled(index == 0)
                Button(action: onMoveRight) {
                    Image(systemName: "chevron.right").font(.caption2)
                }.disabled(index == total - 1)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(Color(.secondarySystemBackground))
        .cornerRadius(14)
    }
}
