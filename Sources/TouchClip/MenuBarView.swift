import AppKit
import SwiftUI
import TouchClipCore

struct MenuBarView: View {
    @Bindable var model: AppModel

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            heroHeaderSection

            if !model.isAccessibilityTrusted {
                accessibilityBanner
            }

            tabPickerSection

            switch model.selectedTab {
            case .overview:
                overviewTabContent
            case .zone:
                zoneTabContent
            case .test:
                testTabContent
            }

            Divider()

            footerSection
        }
        .padding(14)
        .frame(width: 384)
        .onAppear {
            model.isPopoverVisible = true
        }
        .onDisappear {
            model.isPopoverVisible = false
        }
        .onChange(of: model.selectedTab) { _, newTab in
            if newTab == .test {
                model.refreshClipboardPreview()
                NSApp.activate(ignoringOtherApps: true)
            }
        }
    }

    // MARK: - Header & Tabs

    private var heroHeaderSection: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(
                        LinearGradient(
                            colors: model.isEnabled
                                ? [Color(red: 0.13, green: 0.31, blue: 0.76), Color(red: 0.08, green: 0.68, blue: 0.85)]
                                : [Color.gray.opacity(0.45), Color.gray.opacity(0.35)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 34, height: 34)

                Image(systemName: "hand.tap.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("TouchClip")
                    .font(.system(size: 14, weight: .bold))

                HStack(spacing: 5) {
                    Circle()
                        .fill(statusDotColor)
                        .frame(width: 7, height: 7)
                    Text(trackpadStatusText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Button {
                model.openPlaygroundWindow()
            } label: {
                Image(systemName: "macwindow.badge.plus")
                    .font(.system(size: 13, weight: .medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("Открыть зону и песочницу в отдельном окне")

            Toggle("", isOn: $model.isEnabled)
                .toggleStyle(.switch)
                .labelsHidden()
        }
    }

    private var tabPickerSection: some View {
        Picker("Раздел", selection: $model.selectedTab) {
            ForEach(MenuTab.allCases) { tab in
                Label(tab.title, systemImage: tab.systemImage).tag(tab)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    private var accessibilityBanner: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                Text("Нужен доступ «Универсальный доступ»")
                    .font(.caption.weight(.semibold))
            }

            Text("Требуется для чтения выделенного текста и отправки ⌘C / ⌘V / ↩.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Button("Открыть настройки") {
                    model.openAccessibilitySettings()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button("Запросить") {
                    model.requestAccessibilityPermission()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.orange.opacity(0.35), lineWidth: 0.75)
        )
    }

    // MARK: - Tab 1: Overview

    private var overviewTabContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Трекпад · зона \(model.activeWidthPercent)%×\(model.activeHeightPercent)%")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(phaseLabel)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(phaseBadgeColor.opacity(0.16), in: Capsule())
                        .foregroundStyle(phaseBadgeColor)
                }

                TrackpadZoneCanvas(model: model, isInteractive: false, height: 90)
            }

            VStack(spacing: 7) {
                // Gesture 1+2 card
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 8) {
                        keycapBadge("1+2", color: .accentColor)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Копировать / Фото / Вставить")
                                .font(.caption.weight(.semibold))
                            Text("1 палец держит + 2 удара 2-м")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }

                    Picker("Режим действия", selection: $model.mode) {
                        ForEach(GestureActionMode.allCases) { mode in
                            Text(mode.displayTitle).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                .padding(9)
                .background(Color(nsColor: .controlBackgroundColor).opacity(0.65), in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )

                // Gesture 2+2 card
                HStack(spacing: 8) {
                    keycapBadge("2+2", color: .purple)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Enter (↩)")
                            .font(.caption.weight(.semibold))
                        Text("2 пальца лежат + 2 удара 3-м")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $model.enterGestureEnabled)
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .labelsHidden()
                }
                .padding(9)
                .background(Color(nsColor: .controlBackgroundColor).opacity(0.65), in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )

                // Gesture 3+2 card
                HStack(spacing: 8) {
                    keycapBadge("3+2", color: .teal)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Скриншот области (⌃⇧⌘4)")
                            .font(.caption.weight(.semibold))
                        Text("3 пальца лежат + 2 удара 4-м")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $model.screenshotGestureEnabled)
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .labelsHidden()
                }
                .padding(9)
                .background(Color(nsColor: .controlBackgroundColor).opacity(0.65), in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )
            }

            if !model.recentLogs.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Последние события")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)

                    ForEach(model.recentLogs.prefix(3)) { entry in
                        HStack(spacing: 6) {
                            Text(Self.timeFormatter.string(from: entry.timestamp))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.tertiary)
                            Text(entry.message)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(nsColor: .controlBackgroundColor).opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    // MARK: - Tab 2: Zone Editor

    private var zoneTabContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Presets bar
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

            TrackpadZoneCanvas(model: model, isInteractive: true, height: 152)

            // 2x2 independent edge sliders
            VStack(spacing: 8) {
                HStack(spacing: 12) {
                    edgeSlider(title: "Слева", value: $model.zoneLeftPercent, maxVal: min(45, 80 - model.zoneRightPercent))
                    edgeSlider(title: "Справа", value: $model.zoneRightPercent, maxVal: min(45, 80 - model.zoneLeftPercent))
                }
                HStack(spacing: 12) {
                    edgeSlider(title: "Сверху", value: $model.zoneTopPercent, maxVal: min(45, 80 - model.zoneBottomPercent))
                    edgeSlider(title: "Снизу", value: $model.zoneBottomPercent, maxVal: min(45, 80 - model.zoneTopPercent))
                }

                Toggle("Игнорировать нижние углы (ладонь)", isOn: $model.ignoreBottomCorners)
                    .font(.caption)
                    .toggleStyle(.checkbox)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(9)
            .background(Color(nsColor: .controlBackgroundColor).opacity(0.65), in: RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )

            // Timings & Feedback card
            VStack(alignment: .leading, spacing: 7) {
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
            .padding(9)
            .background(Color(nsColor: .controlBackgroundColor).opacity(0.65), in: RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
        }
    }

    // MARK: - Tab 3: Testing Playground

    private var testTabContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Песочница проверки жестов")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    model.openPlaygroundWindow()
                } label: {
                    Label("Отдельное окно", systemImage: "arrow.up.left.and.arrow.down.right")
                        .font(.caption2)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }

            ScrollView {
                TestingPlaygroundView(model: model, isStandaloneWindow: false)
                    .padding(.trailing, 2)
            }
            .frame(maxHeight: 350)
        }
    }

    // MARK: - Footer

    private var footerSection: some View {
        VStack(spacing: 7) {
            HStack {
                Button("Переподключить") {
                    model.reconnectTrackpad()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer()

                Button("Выйти") {
                    model.quitApp()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            if let repoURL = URL(string: "https://github.com/mediatar/touchclip") {
                let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.1.0"
                Link(destination: repoURL) {
                    HStack(spacing: 4) {
                        Text("TouchClip v\(version)")
                        Text("·")
                        Text("Bologa Maxim (@mediatar)")
                    }
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Helpers

    private func keycapBadge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .bold).monospacedDigit())
            .frame(width: 34, height: 24)
            .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(color.opacity(0.35), lineWidth: 0.75)
            )
            .foregroundStyle(color)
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

    // MARK: - Status Computed Properties

    private var statusDotColor: Color {
        if !model.frameworkLoaded {
            return .red
        }
        if !model.isEnabled {
            return .gray
        }
        return model.connectedTrackpadCount > 0 ? .green : .orange
    }

    private var trackpadStatusText: String {
        if !model.frameworkLoaded {
            return "Ошибка MultitouchSupport"
        }
        if !model.isEnabled {
            return "Отключено"
        }
        if model.connectedTrackpadCount > 0 {
            return "Трекпад подключён (\(model.connectedTrackpadCount))"
        }
        return "Трекпад не найден"
    }

    private var phaseLabel: String {
        switch model.currentPhase {
        case .idle:
            return "Ожидание"
        case .anchorHeld:
            return "1 палец"
        case .firstTapDown:
            return "Удар 1"
        case .awaitingSecondTap:
            return "Жду 2-й удар"
        case .secondTapDown:
            return "Удар 2"
        case .cooldown:
            return "Готово"
        case .suppressed:
            return "Другой жест"
        }
    }

    private var phaseBadgeColor: Color {
        switch model.currentPhase {
        case .idle:
            return .secondary
        case .anchorHeld:
            return .blue
        case .firstTapDown, .awaitingSecondTap, .secondTapDown:
            return .accentColor
        case .cooldown:
            return .green
        case .suppressed:
            return .orange
        }
    }
}
