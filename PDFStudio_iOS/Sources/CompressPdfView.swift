import SwiftUI

struct CompressPdfView: View {
    @ObservedObject var vm: MainViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if let target = vm.compressTarget {
                    HStack {
                        Image(systemName: "doc.fill")
                            .font(.title2)
                            .foregroundColor(.red)
                            .padding(10)
                            .background(Color.red.opacity(0.12))
                            .cornerRadius(12)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(target.name)
                                .font(.subheadline.bold())
                                .lineLimit(1)
                            Text("\(target.pageCount) sahifa · Asl hajm: \(formatFileSize(target.originalSizeBytes))")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Button {
                            vm.compressTarget = nil
                            vm.compressedResultPath = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                        .disabled(vm.isCompressing)
                    }
                    .padding()
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(16)

                    Text("Siqish darajasini tanlang")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity, alignment: .leading)

                    ForEach(CompressionPreset.allCases) { preset in
                        let selected = preset == vm.compressPreset
                        let estBytes = Int64(Double(target.originalSizeBytes) * preset.estimatedRatio)
                        Button {
                            if !vm.isCompressing { vm.compressPreset = preset }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(preset.title).font(.subheadline.bold())
                                    Spacer()
                                    Text("~\(formatFileSize(estBytes))")
                                        .font(.caption.bold())
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(selected ? Color.blue.opacity(0.2) : Color.gray.opacity(0.15))
                                        .cornerRadius(10)
                                }
                                Text(preset.subtitle)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.leading)
                                if preset == .balanced {
                                    Text("Tavsiya etiladi")
                                        .font(.caption2.bold())
                                        .foregroundColor(.blue)
                                }
                            }
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(selected ? Color.blue.opacity(0.1) : Color(.secondarySystemBackground))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(selected ? Color.blue : Color.clear, lineWidth: 2)
                            )
                            .cornerRadius(16)
                        }
                        .buttonStyle(.plain)
                    }

                    if vm.isCompressing {
                        VStack(spacing: 8) {
                            let pct = vm.compressProgress.1 > 0 ? Double(vm.compressProgress.0) / Double(vm.compressProgress.1) : 0
                            HStack {
                                Text("\(vm.compressProgress.0) / \(vm.compressProgress.1) sahifa siqilmoqda...")
                                    .font(.caption.bold())
                                Spacer()
                                Text("\(Int(pct * 100))%").font(.caption.bold()).foregroundColor(.blue)
                            }
                            ProgressView(value: pct)
                        }
                        .padding()
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(16)
                    } else {
                        Button {
                            vm.startCompression()
                        } label: {
                            Label("PDF hajmini kichraytirish", systemImage: "bolt.fill")
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity, minHeight: 46)
                        }
                        .buttonStyle(.borderedProminent)
                        .cornerRadius(14)
                    }

                    if let resultPath = vm.compressedResultPath {
                        let orig = max(1, target.originalSizeBytes)
                        let saved = max(0, Int((1.0 - Double(vm.compressedResultBytes) / Double(orig)) * 100))
                        VStack(alignment: .leading, spacing: 10) {
                            Text("PDF muvaffaqiyatli siqildi!").font(.subheadline.bold())
                            Text("\(formatFileSize(orig)) → \(formatFileSize(vm.compressedResultBytes)) (\(saved)% tejaldi)")
                                .font(.caption.bold())
                                .foregroundColor(.green)
                            Button {
                                vm.shareFileURL = URL(fileURLWithPath: resultPath)
                            } label: {
                                Label("Saqlash / Ulashish", systemImage: "square.and.arrow.up")
                                    .frame(maxWidth: .infinity, minHeight: 42)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.green)
                            .cornerRadius(12)
                        }
                        .padding()
                        .background(Color.green.opacity(0.12))
                        .cornerRadius(16)
                    }
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "doc.badge.arrow.up")
                            .font(.system(size: 44))
                            .foregroundColor(.blue)
                        Text("PDF faylni tanlang").font(.headline)
                        Text("Files ilovasidan katta PDF tanlang yoki 1-sahifada yaratilgan PDFni to‘g‘ridan-to‘g‘ri siqing.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                        Button("Fayl tanlash") {
                            vm.showPdfPicker = true
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(32)
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(20)
                }
            }
            .padding()
        }
    }
}
