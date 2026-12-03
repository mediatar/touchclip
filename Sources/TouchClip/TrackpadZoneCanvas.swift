import SwiftUI
import TouchClipCore

struct TrackpadZoneCanvas: View {
    @Bindable var model: AppModel
    let isInteractive: Bool
    let height: CGFloat

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let zone = model.activeZone
            let bounds = zone.clampedBounds()

            let minX = CGFloat(bounds.left) * size.width
            let maxX = CGFloat(1.0 - bounds.right) * size.width
            let minY = CGFloat(bounds.top) * size.height
            let maxY = CGFloat(1.0 - bounds.bottom) * size.height
            let activeRect = CGRect(
                x: minX,
                y: minY,
                width: max(0, maxX - minX),
                height: max(0, maxY - minY)
            )

            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(nsColor: .controlBackgroundColor).opacity(0.95),
                                Color(nsColor: .windowBackgroundColor).opacity(0.85)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                Canvas { context, canvasSize in
                    // Subtle dot grid inside trackpad surface
                    let cols = 10
                    let rows = 6
                    for c in 1..<cols {
                        for r in 1..<rows {
                            let gx = (CGFloat(c) / CGFloat(cols)) * canvasSize.width
                            let gy = (CGFloat(r) / CGFloat(rows)) * canvasSize.height
                            let dot = CGRect(x: gx - 0.8, y: gy - 0.8, width: 1.6, height: 1.6)
                            context.fill(Path(ellipseIn: dot), with: .color(.primary.opacity(0.09)))
                        }
                    }

                    // Ignored dead zone fill (outer margins + optional bottom corners)
                    let outerRect = CGRect(origin: .zero, size: canvasSize)
                    let cMinX = CGFloat(bounds.left) * canvasSize.width
                    let cMaxX = CGFloat(1.0 - bounds.right) * canvasSize.width
                    let cMinY = CGFloat(bounds.top) * canvasSize.height
                    let cMaxY = CGFloat(1.0 - bounds.bottom) * canvasSize.height
                    let cActive = CGRect(
                        x: cMinX,
                        y: cMinY,
                        width: max(0, cMaxX - cMinX),
                        height: max(0, cMaxY - cMinY)
                    )

                    var deadPath = Path()
                    deadPath.addRect(outerRect)
                    deadPath.addRect(cActive)
                    context.fill(deadPath, with: .color(.orange.opacity(0.11)), style: FillStyle(eoFill: true))

                    if zone.ignoreBottomCorners {
                        let cw = CGFloat(TrackpadActiveZone.bottomCornerWidth) * canvasSize.width
                        let ch = CGFloat(TrackpadActiveZone.bottomCornerHeight) * canvasSize.height
                        let bl = CGRect(x: 0, y: canvasSize.height - ch, width: cw, height: ch).intersection(cActive)
                        let br = CGRect(x: canvasSize.width - cw, y: canvasSize.height - ch, width: cw, height: ch).intersection(cActive)
                        if !bl.isNull {
                            context.fill(Path(bl), with: .color(.orange.opacity(0.14)))
                            context.stroke(Path(bl), with: .color(.orange.opacity(0.35)), style: StrokeStyle(lineWidth: 0.75, dash: [3, 2]))
                        }
                        if !br.isNull {
                            context.fill(Path(br), with: .color(.orange.opacity(0.14)))
                            context.stroke(Path(br), with: .color(.orange.opacity(0.35)), style: StrokeStyle(lineWidth: 0.75, dash: [3, 2]))
                        }
                    }

                    // Active zone glow & crisp dashed boundary
                    let activeRounded = Path(roundedRect: cActive, cornerRadius: 6)
                    context.fill(activeRounded, with: .color(.accentColor.opacity(0.06)))
                    context.stroke(
                        activeRounded,
                        with: .color(.accentColor.opacity(0.55)),
                        style: StrokeStyle(lineWidth: 1.2, dash: [5, 3])
                    )

                    // Live touches
                    for touch in model.liveTouches {
                        let normX = CGFloat(min(max(touch.x, 0), 1))
                        let normY = CGFloat(min(max(touch.y, 0), 1))
                        let cx = normX * canvasSize.width
                        let cy = (1.0 - normY) * canvasSize.height
                        let radius: CGFloat = 9.5
                        let inActive = zone.contains(x: touch.x, y: touch.y)

                        let rect = CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2)
                        if inActive {
                            let halo = rect.insetBy(dx: -4, dy: -4)
                            context.fill(Path(ellipseIn: halo), with: .color(.accentColor.opacity(0.16)))
                            context.fill(Path(ellipseIn: rect), with: .color(.accentColor.opacity(0.45)))
                            context.stroke(Path(ellipseIn: rect), with: .color(.accentColor), lineWidth: 1.8)
                        } else {
                            context.fill(Path(ellipseIn: rect), with: .color(.orange.opacity(0.22)))
                            context.stroke(Path(ellipseIn: rect), with: .color(.orange.opacity(0.75)), lineWidth: 1.1)
                            var cross = Path()
                            cross.move(to: CGPoint(x: cx - 3.5, y: cy - 3.5))
                            cross.addLine(to: CGPoint(x: cx + 3.5, y: cy + 3.5))
                            cross.move(to: CGPoint(x: cx + 3.5, y: cy - 3.5))
                            cross.addLine(to: CGPoint(x: cx - 3.5, y: cy + 3.5))
                            context.stroke(cross, with: .color(.orange.opacity(0.85)), lineWidth: 1.1)
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 12))

                if model.liveTouches.isEmpty {
                    Text(isInteractive ? "Потяните синие метки по краям или коснитесь трекпада" : "Коснитесь трекпада для проверки")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                        .allowsHitTesting(false)
                }

                if isInteractive {
                    // Edge percentage labels
                    VStack {
                        Text("В \(Int(model.zoneTopPercent.rounded()))%")
                            .font(.system(size: 9, weight: .medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .padding(.top, 3)
                        Spacer()
                        Text("Н \(Int(model.zoneBottomPercent.rounded()))%")
                            .font(.system(size: 9, weight: .medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .padding(.bottom, 3)
                    }
                    .allowsHitTesting(false)

                    HStack {
                        Text("Л \(Int(model.zoneLeftPercent.rounded()))%")
                            .font(.system(size: 9, weight: .medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .padding(.leading, 5)
                        Spacer()
                        Text("П \(Int(model.zoneRightPercent.rounded()))%")
                            .font(.system(size: 9, weight: .medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .padding(.trailing, 5)
                    }
                    .allowsHitTesting(false)

                    // Left draggable edge handle
                    handlePill(isVertical: true)
                        .position(x: activeRect.minX, y: activeRect.midY)
                        .gesture(
                            DragGesture(minimumDistance: 0, coordinateSpace: .named("trackpadCanvas"))
                                .onChanged { value in
                                    let pct = (value.location.x / max(size.width, 1)) * 100.0
                                    model.zoneLeftPercent = Double(pct).rounded()
                                }
                        )

                    // Right draggable edge handle
                    handlePill(isVertical: true)
                        .position(x: activeRect.maxX, y: activeRect.midY)
                        .gesture(
                            DragGesture(minimumDistance: 0, coordinateSpace: .named("trackpadCanvas"))
                                .onChanged { value in
                                    let pct = ((size.width - value.location.x) / max(size.width, 1)) * 100.0
                                    model.zoneRightPercent = Double(pct).rounded()
                                }
                        )

                    // Top draggable edge handle
                    handlePill(isVertical: false)
                        .position(x: activeRect.midX, y: activeRect.minY)
                        .gesture(
                            DragGesture(minimumDistance: 0, coordinateSpace: .named("trackpadCanvas"))
                                .onChanged { value in
                                    let pct = (value.location.y / max(size.height, 1)) * 100.0
                                    model.zoneTopPercent = Double(pct).rounded()
                                }
                        )

                    // Bottom draggable edge handle
                    handlePill(isVertical: false)
                        .position(x: activeRect.midX, y: activeRect.maxY)
                        .gesture(
                            DragGesture(minimumDistance: 0, coordinateSpace: .named("trackpadCanvas"))
                                .onChanged { value in
                                    let pct = ((size.height - value.location.y) / max(size.height, 1)) * 100.0
                                    model.zoneBottomPercent = Double(pct).rounded()
                                }
                        )
                }

                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .coordinateSpace(name: "trackpadCanvas")
        }
        .frame(height: height)
    }

    private func handlePill(isVertical: Bool) -> some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(Color.accentColor)
            .frame(width: isVertical ? 7 : 26, height: isVertical ? 26 : 7)
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(Color.white.opacity(0.85), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.28), radius: 2, y: 1)
            .padding(6)
            .contentShape(Rectangle())
    }
}
