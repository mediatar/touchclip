import SwiftUI
import TouchClipCore

struct TestingPlaygroundView: View {
    @Bindable var model: AppModel
    let isStandaloneWindow: Bool

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            countersCard
            copyTestCard
            pasteAndEnterTestCard
            screenshotTestCard
            logCard
        }
    }

    // MARK: - Cards

    private var countersCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Счётчик срабатываний", systemImage: "waveform.path.ecg")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if let last = model.lastTriggeredLabel {
                    Text("Последнее: \(last)")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(Color.accentColor)
                }
                Button("Сбросить") {
                    model.resetPlaygroundStats()
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }

            HStack(spacing: 6) {
                counterPill(title: "⌘C", subtitle: "Копир.", count: model.copyCount, color: .accentColor)
                counterPill(title: "⌘V", subtitle: "Вставка", count: model.pasteCount, color: .green)
                counterPill(title: "↩", subtitle: "Enter", count: model.enterCount, color: .purple)
                counterPill(title: "⌖", subtitle: "Скрин", count: model.screenshotCount, color: .teal)
            }
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.65), in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private var copyTestCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                badge("1+2", color: .accentColor)
                Text("Тест копирования")
                    .font(.caption.weight(.semibold))
                Spacer()
                Button {
                    model.refreshClipboardPreview()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption2)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Обновить превью буфера обмена")
            }

            Text("Выдели эту тестовую фразу курсором и дважды коснись 2-м пальцем (не отпуская 1-й).")
                .font(.caption)
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 7))
                .overlay(
                    RoundedRectangle(cornerRadius: 7)
                        .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                )

            HStack(spacing: 6) {
                Text("Буфер:")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                Text(model.clipboardPreview)
                    .font(.caption2)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.65), in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private var pasteAndEnterTestCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                badge("1+2", color: .green)
                badge("2+2", color: .purple)
                Text("Тест вставки и Enter")
                    .font(.caption.weight(.semibold))
                Spacer()
            }

            TextField("Поставь курсор: 1+2 вставит, 2+2 отправит Enter...", text: $model.playgroundInput)
                .textFieldStyle(.roundedBorder)
                .font(.caption)
                .onSubmit {
                    model.submitPlaygroundInput()
                }

            if let submitted = model.playgroundLastSubmitted {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption2)
                        .foregroundStyle(.green)
                    Text("Отправлено через Enter (×\(model.playgroundSubmitCount)): «\(submitted)»")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.65), in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private var screenshotTestCard: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 8)
                .fill(
                    LinearGradient(
                        colors: [.indigo, .cyan],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 42, height: 42)
                .overlay(
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                )

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    badge("3+2", color: .teal)
                    Text("Тест скриншота области")
                        .font(.caption.weight(.semibold))
                }
                Text("Держи 3 пальца + 2 удара 4-м и выдели этот блок — снимок сразу попадёт в буфер.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.65), in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private var logCard: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Живой лог")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            if model.recentLogs.isEmpty {
                Text("Пока нет событий")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            } else {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(model.recentLogs.prefix(isStandaloneWindow ? 6 : 4)) { entry in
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
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.65), in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    // MARK: - Helpers

    private func counterPill(title: String, subtitle: String, count: Int, color: Color) -> some View {
        VStack(spacing: 2) {
            Text("\(count)")
                .font(.system(size: 14, weight: .bold).monospacedDigit())
                .foregroundStyle(color)
            Text("\(title) · \(subtitle)")
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold).monospacedDigit())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.18), in: RoundedRectangle(cornerRadius: 5))
            .foregroundStyle(color)
    }
}
