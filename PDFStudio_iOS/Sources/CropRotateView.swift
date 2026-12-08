import SwiftUI

private enum iOSCropDragMode {
    case none, move, topLeft, topRight, bottomLeft, bottomRight, left, right, top, bottom
}

struct CropRotateView: View {
    let photo: PhotoItem
    var onCancel: () -> Void
    var onSave: (CGFloat, CGFloat, CGFloat, CGFloat, Int) -> Void

    @State private var rotation: Int = 0
    @State private var left: CGFloat = 0.05
    @State private var top: CGFloat = 0.05
    @State private var right: CGFloat = 0.95
    @State private var bottom: CGFloat = 0.95
    @State private var activeMode: iOSCropDragMode = .none
    @State private var dragStartRect: (CGFloat, CGFloat, CGFloat, CGFloat)?

    var body: some View {
        let image = UIImage(contentsOfFile: photo.filePath)

        VStack(spacing: 0) {
            HStack {
                Button("Bekor qilish") { onCancel() }
                    .foregroundColor(.white)
                Spacer()
                Text("Burchaklardan tortib qirqing")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.white)
                Spacer()
                Button("Saqlash") {
                    onSave(left, top, right, bottom, rotation)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
            .background(Color(red: 0.06, green: 0.09, blue: 0.16))

            GeometryReader { geo in
                if let uiImage = image {
                    let swap = rotation % 180 != 0
                    let bmpW = swap ? uiImage.size.height : uiImage.size.width
                    let bmpH = swap ? uiImage.size.width : uiImage.size.height
                    let scale = min(geo.size.width / max(bmpW, 1), geo.size.height / max(bmpH, 1))
                    let drawW = bmpW * scale
                    let drawH = bmpH * scale
                    let offsetX = (geo.size.width - drawW) / 2
                    let offsetY = (geo.size.height - drawH) / 2

                    ZStack {
                        Image(uiImage: uiImage)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .rotationEffect(.degrees(Double(rotation)))
                            .frame(width: geo.size.width, height: geo.size.height)

                        Canvas { ctx, _ in
                            let rx = offsetX + left * drawW
                            let ry = offsetY + top * drawH
                            let rw = (right - left) * drawW
                            let rh = (bottom - top) * drawH

                            let dim = Color.black.opacity(0.6)
                            ctx.fill(Path(CGRect(x: offsetX, y: offsetY, width: drawW, height: max(0, ry - offsetY))), with: .color(dim))
                            ctx.fill(Path(CGRect(x: offsetX, y: ry + rh, width: drawW, height: max(0, offsetY + drawH - (ry + rh)))), with: .color(dim))
                            ctx.fill(Path(CGRect(x: offsetX, y: ry, width: max(0, rx - offsetX), height: rh)), with: .color(dim))
                            ctx.fill(Path(CGRect(x: rx + rw, y: ry, width: max(0, offsetX + drawW - (rx + rw)), height: rh)), with: .color(dim))

                            ctx.stroke(Path(CGRect(x: rx, y: ry, width: rw, height: rh)), with: .color(.white), lineWidth: 2)

                            let len: CGFloat = 24
                            var corners = Path()
                            corners.move(to: CGPoint(x: rx, y: ry + len)); corners.addLine(to: CGPoint(x: rx, y: ry)); corners.addLine(to: CGPoint(x: rx + len, y: ry))
                            corners.move(to: CGPoint(x: rx + rw - len, y: ry)); corners.addLine(to: CGPoint(x: rx + rw, y: ry)); corners.addLine(to: CGPoint(x: rx + rw, y: ry + len))
                            corners.move(to: CGPoint(x: rx, y: ry + rh - len)); corners.addLine(to: CGPoint(x: rx, y: ry + rh)); corners.addLine(to: CGPoint(x: rx + len, y: ry + rh))
                            corners.move(to: CGPoint(x: rx + rw - len, y: ry + rh)); corners.addLine(to: CGPoint(x: rx + rw, y: ry + rh)); corners.addLine(to: CGPoint(x: rx + rw, y: ry + rh - len))
                            ctx.stroke(corners, with: .color(.blue), lineWidth: 5)
                        }
                    }
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                if activeMode == .none {
                                    dragStartRect = (left, top, right, bottom)
                                    let sx = value.startLocation.x
                                    let sy = value.startLocation.y
                                    let rx = offsetX + left * drawW
                                    let ry = offsetY + top * drawH
                                    let rr = offsetX + right * drawW
                                    let rb = offsetY + bottom * drawH
                                    let hit: CGFloat = 34

                                    if hypot(sx - rx, sy - ry) < hit { activeMode = .topLeft }
                                    else if hypot(sx - rr, sy - ry) < hit { activeMode = .topRight }
                                    else if hypot(sx - rx, sy - rb) < hit { activeMode = .bottomLeft }
                                    else if hypot(sx - rr, sy - rb) < hit { activeMode = .bottomRight }
                                    else if abs(sx - rx) < hit * 0.75 && sy >= ry && sy <= rb { activeMode = .left }
                                    else if abs(sx - rr) < hit * 0.75 && sy >= ry && sy <= rb { activeMode = .right }
                                    else if abs(sy - ry) < hit * 0.75 && sx >= rx && sx <= rr { activeMode = .top }
                                    else if abs(sy - rb) < hit * 0.75 && sx >= rx && sx <= rr { activeMode = .bottom }
                                    else if sx >= rx && sx <= rr && sy >= ry && sy <= rb { activeMode = .move }
                                }

                                guard let base = dragStartRect else { return }
                                let dx = value.translation.width / max(drawW, 1)
                                let dy = value.translation.height / max(drawH, 1)
                                let minS: CGFloat = 0.12

                                switch activeMode {
                                case .topLeft:
                                    left = min(max(0, base.0 + dx), base.2 - minS)
                                    top = min(max(0, base.1 + dy), base.3 - minS)
                                case .topRight:
                                    right = max(min(1, base.2 + dx), base.0 + minS)
                                    top = min(max(0, base.1 + dy), base.3 - minS)
                                case .bottomLeft:
                                    left = min(max(0, base.0 + dx), base.2 - minS)
                                    bottom = max(min(1, base.3 + dy), base.1 + minS)
                                case .bottomRight:
                                    right = max(min(1, base.2 + dx), base.0 + minS)
                                    bottom = max(min(1, base.3 + dy), base.1 + minS)
                                case .left: left = min(max(0, base.0 + dx), base.2 - minS)
                                case .right: right = max(min(1, base.2 + dx), base.0 + minS)
                                case .top: top = min(max(0, base.1 + dy), base.3 - minS)
                                case .bottom: bottom = max(min(1, base.3 + dy), base.1 + minS)
                                case .move:
                                    let w = base.2 - base.0
                                    let h = base.3 - base.1
                                    let nl = min(max(0, base.0 + dx), 1 - w)
                                    let nt = min(max(0, base.1 + dy), 1 - h)
                                    left = nl; right = nl + w
                                    top = nt; bottom = nt + h
                                case .none: break
                                }
                            }
                            .onEnded { _ in
                                activeMode = .none
                                dragStartRect = nil
                            }
                    )
                }
            }
            .padding(16)
            .background(Color.black)

            HStack(spacing: 12) {
                Button("Asl holi") { left = 0; top = 0; right = 1; bottom = 1 }
                    .buttonStyle(.bordered)
                Button("10% kesish") { left = 0.08; top = 0.08; right = 0.92; bottom = 0.92 }
                    .buttonStyle(.bordered)
                Button {
                    rotation = (rotation + 90) % 360
                } label: {
                    Label("90°", systemImage: "rotate.right")
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
            .frame(maxWidth: .infinity)
            .background(Color(red: 0.06, green: 0.09, blue: 0.16))
        }
    }
}
