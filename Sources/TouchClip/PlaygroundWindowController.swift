import AppKit
import SwiftUI
import TouchClipCore

@MainActor
final class PlaygroundWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private weak var boundModel: AppModel?

    func show(model: AppModel) {
        boundModel = model

        let targetWindow: NSWindow
        if let existing = window {
            targetWindow = existing
        } else {
            let created = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 780, height: 550),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false
            )
            created.title = "TouchClip — Зона трекпада и тестирование"
            created.minSize = NSSize(width: 700, height: 500)
            created.isReleasedWhenClosed = false
            created.center()
            created.delegate = self
            created.contentView = NSHostingView(rootView: PlaygroundWindowContentView(model: model))
            self.window = created
            targetWindow = created
        }

        model.isPlaygroundWindowOpen = true
        NSApp.activate(ignoringOtherApps: true)
        targetWindow.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        boundModel?.isPlaygroundWindowOpen = false
    }
}

private struct PlaygroundWindowContentView: View {
    @Bindable var model: AppModel

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            // Left column: Interactive trackpad zone editor & timings
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Label("Рабочая зона трекпада", systemImage: "viewfinder")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Text("\(model.activeWidthPercent)% × \(model.activeHeightPercent)%")
                                .font(.caption.monospacedDigit())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Color.accentColor.opacity(0.14), in: Capsule())
                                .foregroundStyle(Color.accentColor)
                        }

                        TrackpadZoneCanvas(model: model, isInteractive: true, height: 210)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(TrackpadZonePreset.allCases) { preset in
                                    Button(preset.title) {
                                        model.applyZonePreset(preset)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                            }
                        }

                        VStack(spacing: 8) {
                            HStack(spacing: 12) {
                                edgeSlider(title: "Слева", value: $model.zoneLeftPercent, maxVal: min(45, 80 - model.zoneRightPercent))
                                edgeSlider(title: "Справа", value: $model.zoneRightPercent, maxVal: min(45, 80 - model.zoneLeftPercent))
                            }
                            HStack(spacing: 12) {
                                edgeSlider(title: "Сверху", value: $model.zoneTopPercent, maxVal: min(45, 80 - model.zoneBottomPercent))
                                edgeSlider(title: "Снизу", value: $model.zoneBottomPercent, maxVal: min(45, 80 - model.zoneTopPercent))
                            }
                        }

                        Toggle("Игнорировать нижние углы (ладонь)", isOn: $model.ignoreBottomCorners)
                            .font(.caption)
                            .toggleStyle(.checkbox)
                    }
                    .padding(12)
                    .background(Color(nsColor: .controlBackgroundColor).opacity(0.65), in: RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                    )

                    VStack(alignment: .leading, spacing: 8) {
                        Label("Тайминги и отклик", systemImage: "slider.horizontal.3")
                            .font(.subheadline.weight(.semibold))

                        HStack(spacing: 12) {
                            timingSlider(title: "Макс. удар", value: $model.maxTapDurationMs, range: 150...400)
                            timingSlider(title: "Интервал", value: $model.maxInterTapIntervalMs, range: 200...600)
                        }

                        HStack(spacing: 16) {
                            Toggle("HUD-уведомление", isOn: $model.showHUD)
                                .font(.caption)
                                .toggleStyle(.checkbox)
                            Toggle("Виброотклик", isOn: $model.hapticFeedback)
                                .font(.caption)
                                .toggleStyle(.checkbox)
                        }
                    }
                    .padding(12)
                    .background(Color(nsColor: .controlBackgroundColor).opacity(0.65), in: RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                    )
                }
            }
            .frame(width: 350)

            // Right column: Interactive gesture testing playground
            ScrollView {
                TestingPlaygroundView(model: model, isStandaloneWindow: true)
            }
        }
        .padding(16)
        .frame(minWidth: 700, minHeight: 500)
    }

    private func edgeSlider(title: String, value: Binding<Double>, maxVal: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                    .font(.caption)
                Spacer()
                Text("\(Int(value.wrappedValue.rounded()))%")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: 0...max(1, maxVal), step: 1)
                .controlSize(.small)
        }
    }

    private func timingSlider(title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                    .font(.caption)
                Spacer()
                Text("\(Int(value.wrappedValue)) мс")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: range, step: 10)
                .controlSize(.small)
        }
    }
}
