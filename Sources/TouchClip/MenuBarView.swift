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
        VStack(alignment: .leading, spacing: 12) {
            headerSection

            if !model.isAccessibilityTrusted {
                accessibilityBanner
            }

            trackpadVisualizerSection

            Divider()

            modeSection

            sensitivitySection

            togglesSection

            if !model.recentLogs.isEmpty {
                Divider()
                logsSection
            }

            Divider()

            footerSection
        }
        .padding(14)
        .frame(width: 340)
        .onAppear {
            model.isPopoverVisible = true
        }
        .onDisappear {
            model.isPopoverVisible = false
        }
    }

    // MARK: - Sections

    private var headerSection: some View {
        HStack(spacing: 10) {
            Image(systemName: "hand.tap.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(model.isEnabled ? Color.accentColor : Color.secondary)

            VStack(alignment: .leading, spacing: 2) {
                Text("TouchClip")
                    .font(.headline)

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

            Toggle("", isOn: $model.isEnabled)
                .toggleStyle(.switch)
                .labelsHidden()
        }
    }

    private var accessibilityBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                Text("Нужен доступ «Универсальный доступ»")
                    .font(.subheadline.weight(.semibold))
            }

            Text("Требуется для чтения выделенного текста и отправки ⌘C / ⌘V в активное окно.")
                .font(.caption)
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
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Color.orange.opacity(0.35), lineWidth: 0.75)
        )
    }

    private var trackpadVisualizerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Трекпад (тест жеста)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(phaseLabel)
                    .font(.caption2.weight(.medium))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(phaseBadgeColor.opacity(0.16), in: Capsule())
                    .foregroundStyle(phaseBadgeColor)
            }

            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                    )

                if model.liveTouches.isEmpty {
                    Text("Держите 1 палец и дважды коснитесь 2-м")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }

                Canvas { context, size in
                    let margin = CGFloat(min(max(model.edgeMarginPercent / 100.0, 0), 0.45))
                    if margin > 0 {
                        let outerRect = CGRect(origin: .zero, size: size)
                        let innerRect = CGRect(
                            x: margin * size.width,
                            y: margin * size.height,
                            width: (1.0 - 2.0 * margin) * size.width,
                            height: (1.0 - 2.0 * margin) * size.height
                        )
                        var deadZonePath = Path()
                        deadZonePath.addRect(outerRect)
                        deadZonePath.addRect(innerRect)
                        context.fill(deadZonePath, with: .color(.orange.opacity(0.08)), style: FillStyle(eoFill: true))
                        context.stroke(
                            Path(roundedRect: innerRect, cornerRadius: 4),
                            with: .color(.accentColor.opacity(0.35)),
                            style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                        )
                    }

                    for touch in model.liveTouches {
                        let normX = CGFloat(min(max(touch.x, 0), 1))
                        let normY = CGFloat(min(max(touch.y, 0), 1))
                        let cx = normX * size.width
                        let cy = (1.0 - normY) * size.height
                        let radius: CGFloat = 10
                        let inActiveZone = normX >= margin && normX <= (1.0 - margin)
                            && normY >= margin && normY <= (1.0 - margin)

                        let rect = CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2)
                        if inActiveZone {
                            context.fill(Path(ellipseIn: rect), with: .color(.accentColor.opacity(0.35)))
                            context.stroke(Path(ellipseIn: rect), with: .color(.accentColor), lineWidth: 1.5)
                        } else {
                            context.fill(Path(ellipseIn: rect), with: .color(.orange.opacity(0.22)))
                            context.stroke(Path(ellipseIn: rect), with: .color(.orange.opacity(0.65)), lineWidth: 1)
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .frame(height: 82)
        }
    }

    private var modeSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Режим действия")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)

            Picker("Режим действия", selection: $model.mode) {
                ForEach(GestureActionMode.allCases) { mode in
                    Text(mode.displayTitle).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            if model.mode == .smart {
                Text("Авто: копирует выделенный текст (⌘C) или вставляет (⌘V) в поле ввода.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var sensitivitySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("Макс. длительность удара")
                        .font(.caption)
                    Spacer()
                    Text("\(Int(model.maxTapDurationMs)) мс")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Slider(value: $model.maxTapDurationMs, in: 150...400, step: 10)
                    .controlSize(.small)
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("Интервал между ударами")
                        .font(.caption)
                    Spacer()
                    Text("\(Int(model.maxInterTapIntervalMs)) мс")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Slider(value: $model.maxInterTapIntervalMs, in: 200...600, step: 10)
                    .controlSize(.small)
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("Игнор краёв трекпада")
                        .font(.caption)
                    Spacer()
                    Text("\(Int(model.edgeMarginPercent))%")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Slider(value: $model.edgeMarginPercent, in: 0...30, step: 1)
                    .controlSize(.small)
            }
        }
    }

    private var togglesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle("Показывать HUD-уведомление", isOn: $model.showHUD)
                .font(.caption)
                .toggleStyle(.checkbox)

            Toggle("Виброотклик трекпада", isOn: $model.hapticFeedback)
                .font(.caption)
                .toggleStyle(.checkbox)

            Toggle("Enter: 2 пальца лежат + 2 удара 3-м", isOn: $model.enterGestureEnabled)
                .font(.caption)
                .toggleStyle(.checkbox)

            Toggle("Скриншот области: 3 пальца + 2 удара 4-м", isOn: $model.screenshotGestureEnabled)
                .font(.caption)
                .toggleStyle(.checkbox)
        }
    }

    private var logsSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Последние события")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 2) {
                ForEach(model.recentLogs.prefix(5)) { entry in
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
        }
    }

    private var footerSection: some View {
        VStack(spacing: 8) {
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
                let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.1"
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
