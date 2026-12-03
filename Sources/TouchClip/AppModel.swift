import AppKit
import Foundation
import Observation
import TouchClipCore

enum MenuTab: String, CaseIterable, Identifiable {
    case overview
    case zone
    case test

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "Главная"
        case .zone: return "Зона"
        case .test: return "Тест"
        }
    }

    var systemImage: String {
        switch self {
        case .overview: return "sparkles"
        case .zone: return "viewfinder"
        case .test: return "flask"
        }
    }
}

struct LogEntry: Identifiable, Sendable {
    let id = UUID()
    let timestamp: Date
    let message: String
}

private final class GestureProcessor: @unchecked Sendable {
    private let lock = NSLock()
    private let recognizer = TipDoubleTapRecognizer()
    private let enterRecognizer = TwoHoldDoubleTapRecognizer()
    private let screenshotRecognizer = ThreeHoldDoubleTapRecognizer()
    private var isEnabled = true
    private var enterEnabled = true
    private var screenshotEnabled = true
    private var shouldPublishVisualizer = false
    private var lastVisualizerUpdateTime: Double = 0

    func setEnabled(_ enabled: Bool) {
        lock.lock()
        isEnabled = enabled
        if !enabled {
            recognizer.reset()
            enterRecognizer.reset()
            screenshotRecognizer.reset()
        }
        lock.unlock()
    }

    func setEnterEnabled(_ enabled: Bool) {
        lock.lock()
        enterEnabled = enabled
        if !enabled {
            enterRecognizer.reset()
        }
        lock.unlock()
    }

    func setScreenshotEnabled(_ enabled: Bool) {
        lock.lock()
        screenshotEnabled = enabled
        if !enabled {
            screenshotRecognizer.reset()
        }
        lock.unlock()
    }

    func updateConfig(_ config: RecognizerConfig) {
        lock.lock()
        recognizer.config = config
        enterRecognizer.config = config
        screenshotRecognizer.config = config
        lock.unlock()
    }

    func setPublishVisualizer(_ publish: Bool) {
        lock.lock()
        shouldPublishVisualizer = publish
        lock.unlock()
    }

    func process(
        contacts: [TouchContact],
        timestamp: Double
    ) -> (event: GestureEvent?, phase: RecognizerPhase, visualizerContacts: [TouchContact]?) {
        lock.lock()
        defer { lock.unlock() }

        let event: GestureEvent?
        if isEnabled {
            let tipEvent = recognizer.processFrame(contacts: contacts, timestamp: timestamp)
            let enterEvent = enterEnabled
                ? enterRecognizer.processFrame(contacts: contacts, timestamp: timestamp)
                : nil
            let screenshotEvent = screenshotEnabled
                ? screenshotRecognizer.processFrame(contacts: contacts, timestamp: timestamp)
                : nil

            if screenshotEvent == .screenshotTriggered {
                recognizer.reset()
                enterRecognizer.reset()
                event = .screenshotTriggered
            } else if enterEvent == .enterTriggered {
                recognizer.reset()
                screenshotRecognizer.reset()
                event = .enterTriggered
            } else if tipEvent == .doubleTapTriggered {
                enterRecognizer.reset()
                screenshotRecognizer.reset()
                event = .doubleTapTriggered
            } else {
                event = screenshotEvent ?? enterEvent ?? tipEvent
            }
        } else {
            event = nil
        }

        let screenshotPhase = screenshotRecognizer.phase
        let enterPhase = enterRecognizer.phase
        let currentPhase: RecognizerPhase
        if screenshotPhase != .idle {
            currentPhase = screenshotPhase
        } else if enterPhase != .idle {
            currentPhase = enterPhase
        } else {
            currentPhase = recognizer.phase
        }

        var visualContacts: [TouchContact]?
        if shouldPublishVisualizer {
            let active = contacts.filter(\.isActiveTouch)
            if event != nil || (timestamp - lastVisualizerUpdateTime) >= (1.0 / 30.0) || active.isEmpty {
                lastVisualizerUpdateTime = timestamp
                visualContacts = active
            }
        }

        return (event, currentPhase, visualContacts)
    }
}

@MainActor
@Observable
final class AppModel {
    private enum DefaultsKey {
        static let isEnabled = "TouchClip.isEnabled"
        static let mode = "TouchClip.mode"
        static let maxTapDurationMs = "TouchClip.maxTapDurationMs"
        static let maxInterTapIntervalMs = "TouchClip.maxInterTapIntervalMs"
        static let legacyEdgeMarginPercent = "TouchClip.edgeMarginPercent"
        static let zoneLeftPercent = "TouchClip.zoneLeftPercent"
        static let zoneRightPercent = "TouchClip.zoneRightPercent"
        static let zoneTopPercent = "TouchClip.zoneTopPercent"
        static let zoneBottomPercent = "TouchClip.zoneBottomPercent"
        static let ignoreBottomCorners = "TouchClip.ignoreBottomCorners"
        static let showHUD = "TouchClip.showHUD"
        static let hapticFeedback = "TouchClip.hapticFeedback"
        static let enterGesture = "TouchClip.enterGesture"
        static let screenshotGesture = "TouchClip.screenshotGesture"
    }

    var isEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: DefaultsKey.isEnabled)
            processor.setEnabled(isEnabled)
        }
    }

    var mode: GestureActionMode {
        didSet {
            UserDefaults.standard.set(mode.rawValue, forKey: DefaultsKey.mode)
        }
    }

    var maxTapDurationMs: Double {
        didSet {
            UserDefaults.standard.set(maxTapDurationMs, forKey: DefaultsKey.maxTapDurationMs)
            syncRecognizerConfig()
        }
    }

    var maxInterTapIntervalMs: Double {
        didSet {
            UserDefaults.standard.set(maxInterTapIntervalMs, forKey: DefaultsKey.maxInterTapIntervalMs)
            syncRecognizerConfig()
        }
    }

    var zoneLeftPercent: Double {
        didSet {
            let clamped = min(max(zoneLeftPercent, 0.0), min(45.0, 80.0 - zoneRightPercent))
            if abs(clamped - zoneLeftPercent) > 0.001 {
                zoneLeftPercent = clamped
                return
            }
            UserDefaults.standard.set(zoneLeftPercent, forKey: DefaultsKey.zoneLeftPercent)
            syncRecognizerConfig()
        }
    }

    var zoneRightPercent: Double {
        didSet {
            let clamped = min(max(zoneRightPercent, 0.0), min(45.0, 80.0 - zoneLeftPercent))
            if abs(clamped - zoneRightPercent) > 0.001 {
                zoneRightPercent = clamped
                return
            }
            UserDefaults.standard.set(zoneRightPercent, forKey: DefaultsKey.zoneRightPercent)
            syncRecognizerConfig()
        }
    }

    var zoneTopPercent: Double {
        didSet {
            let clamped = min(max(zoneTopPercent, 0.0), min(45.0, 80.0 - zoneBottomPercent))
            if abs(clamped - zoneTopPercent) > 0.001 {
                zoneTopPercent = clamped
                return
            }
            UserDefaults.standard.set(zoneTopPercent, forKey: DefaultsKey.zoneTopPercent)
            syncRecognizerConfig()
        }
    }

    var zoneBottomPercent: Double {
        didSet {
            let clamped = min(max(zoneBottomPercent, 0.0), min(45.0, 80.0 - zoneTopPercent))
            if abs(clamped - zoneBottomPercent) > 0.001 {
                zoneBottomPercent = clamped
                return
            }
            UserDefaults.standard.set(zoneBottomPercent, forKey: DefaultsKey.zoneBottomPercent)
            syncRecognizerConfig()
        }
    }

    var ignoreBottomCorners: Bool {
        didSet {
            UserDefaults.standard.set(ignoreBottomCorners, forKey: DefaultsKey.ignoreBottomCorners)
            syncRecognizerConfig()
        }
    }

    var showHUD: Bool {
        didSet {
            UserDefaults.standard.set(showHUD, forKey: DefaultsKey.showHUD)
        }
    }

    var hapticFeedback: Bool {
        didSet {
            UserDefaults.standard.set(hapticFeedback, forKey: DefaultsKey.hapticFeedback)
        }
    }

    var enterGestureEnabled: Bool {
        didSet {
            UserDefaults.standard.set(enterGestureEnabled, forKey: DefaultsKey.enterGesture)
            processor.setEnterEnabled(enterGestureEnabled)
        }
    }

    var screenshotGestureEnabled: Bool {
        didSet {
            UserDefaults.standard.set(screenshotGestureEnabled, forKey: DefaultsKey.screenshotGesture)
            processor.setScreenshotEnabled(screenshotGestureEnabled)
        }
    }

    var activeZone: TrackpadActiveZone {
        TrackpadActiveZone(
            left: Float(zoneLeftPercent / 100.0),
            right: Float(zoneRightPercent / 100.0),
            top: Float(zoneTopPercent / 100.0),
            bottom: Float(zoneBottomPercent / 100.0),
            ignoreBottomCorners: ignoreBottomCorners
        )
    }

    var activeWidthPercent: Int {
        Int((100.0 - zoneLeftPercent - zoneRightPercent).rounded())
    }

    var activeHeightPercent: Int {
        Int((100.0 - zoneTopPercent - zoneBottomPercent).rounded())
    }

    var isAccessibilityTrusted: Bool = false
    var connectedTrackpadCount: Int32 = 0
    var frameworkLoaded: Bool = true
    var currentPhase: RecognizerPhase = .idle
    var liveTouches: [TouchContact] = []
    var recentLogs: [LogEntry] = []

    // UI & Testing Playground state (stored here to avoid SwiftUIMacros @State dependency)
    var selectedTab: MenuTab = .overview
    var playgroundInput: String = ""
    var playgroundLastSubmitted: String? = nil
    var playgroundSubmitCount: Int = 0
    var copyCount: Int = 0
    var pasteCount: Int = 0
    var enterCount: Int = 0
    var screenshotCount: Int = 0
    var lastTriggeredLabel: String? = nil
    var clipboardPreview: String = "Пусто"

    var isPopoverVisible: Bool = false {
        didSet {
            updateVisualizerPublishing()
            if isPopoverVisible {
                refreshAccessibilityStatus()
                refreshClipboardPreview()
            }
        }
    }

    var isPlaygroundWindowOpen: Bool = false {
        didSet {
            updateVisualizerPublishing()
            if isPlaygroundWindowOpen {
                refreshAccessibilityStatus()
                refreshClipboardPreview()
            }
        }
    }

    private let multitouchManager = MultitouchManager()
    private let mouseTracker = MouseSelectionTracker()
    private let hudController = HUDOverlayController()
    private let playgroundWindowController = PlaygroundWindowController()
    private let processor = GestureProcessor()

    @ObservationIgnored private var wakeObserver: NSObjectProtocol?
    @ObservationIgnored private var appActivateObserver: NSObjectProtocol?
    @ObservationIgnored private var trustPollTask: Task<Void, Never>?

    init() {
        let defaults = UserDefaults.standard
        self.isEnabled = defaults.object(forKey: DefaultsKey.isEnabled) as? Bool ?? true
        if let rawMode = defaults.string(forKey: DefaultsKey.mode),
           let parsedMode = GestureActionMode(rawValue: rawMode) {
            self.mode = parsedMode
        } else {
            self.mode = .smart
        }

        let storedTapMs = defaults.object(forKey: DefaultsKey.maxTapDurationMs) as? Double ?? 280.0
        let storedIntervalMs = defaults.object(forKey: DefaultsKey.maxInterTapIntervalMs) as? Double ?? 400.0
        let legacyMargin = defaults.object(forKey: DefaultsKey.legacyEdgeMarginPercent) as? Double ?? 15.0

        let rawLeft = defaults.object(forKey: DefaultsKey.zoneLeftPercent) as? Double ?? legacyMargin
        let rawRight = defaults.object(forKey: DefaultsKey.zoneRightPercent) as? Double ?? legacyMargin
        let rawTop = defaults.object(forKey: DefaultsKey.zoneTopPercent) as? Double ?? legacyMargin
        let rawBottom = defaults.object(forKey: DefaultsKey.zoneBottomPercent) as? Double ?? legacyMargin

        var clampedLeft = min(max(rawLeft, 0.0), 45.0)
        var clampedRight = min(max(rawRight, 0.0), 45.0)
        if clampedLeft + clampedRight > 80.0 {
            let scale = 80.0 / (clampedLeft + clampedRight)
            clampedLeft *= scale
            clampedRight *= scale
        }

        var clampedTop = min(max(rawTop, 0.0), 45.0)
        var clampedBottom = min(max(rawBottom, 0.0), 45.0)
        if clampedTop + clampedBottom > 80.0 {
            let scale = 80.0 / (clampedTop + clampedBottom)
            clampedTop *= scale
            clampedBottom *= scale
        }

        self.maxTapDurationMs = min(max(storedTapMs, 150.0), 400.0)
        self.maxInterTapIntervalMs = min(max(storedIntervalMs, 200.0), 600.0)
        self.zoneLeftPercent = clampedLeft
        self.zoneRightPercent = clampedRight
        self.zoneTopPercent = clampedTop
        self.zoneBottomPercent = clampedBottom
        self.ignoreBottomCorners = defaults.object(forKey: DefaultsKey.ignoreBottomCorners) as? Bool ?? false
        self.showHUD = defaults.object(forKey: DefaultsKey.showHUD) as? Bool ?? true
        self.hapticFeedback = defaults.object(forKey: DefaultsKey.hapticFeedback) as? Bool ?? true
        self.enterGestureEnabled = defaults.object(forKey: DefaultsKey.enterGesture) as? Bool ?? true
        self.screenshotGestureEnabled = defaults.object(forKey: DefaultsKey.screenshotGesture) as? Bool ?? true

        processor.setEnabled(isEnabled)
        processor.setEnterEnabled(enterGestureEnabled)
        processor.setScreenshotEnabled(screenshotGestureEnabled)
        syncRecognizerConfig()

        startServices()
        observeSystemWake()
        observeFrontmostAppChanges()
        startTrustPollingIfNeeded()
        refreshClipboardPreview()
    }

    func applyZonePreset(_ preset: TrackpadZonePreset) {
        let z = preset.zone
        zoneLeftPercent = Double(z.left) * 100.0
        zoneRightPercent = Double(z.right) * 100.0
        zoneTopPercent = Double(z.top) * 100.0
        zoneBottomPercent = Double(z.bottom) * 100.0
        ignoreBottomCorners = z.ignoreBottomCorners
        appendLog("Зона: пресет «\(preset.title)»")
    }

    func refreshClipboardPreview() {
        let pb = NSPasteboard.general
        if let str = pb.string(forType: .string) {
            let clean = str.trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "\n", with: " ")
            if clean.isEmpty {
                clipboardPreview = "Пустая строка"
            } else if clean.count > 90 {
                clipboardPreview = String(clean.prefix(87)) + "..."
            } else {
                clipboardPreview = clean
            }
        } else if let image = NSImage(pasteboard: pb) {
            let w = Int(image.size.width)
            let h = Int(image.size.height)
            clipboardPreview = "Изображение (\(w)×\(h))"
        } else {
            clipboardPreview = "Пусто"
        }
    }

    func submitPlaygroundInput() {
        let text = playgroundInput.trimmingCharacters(in: .newlines)
        playgroundLastSubmitted = text.isEmpty ? "(пусто)" : text
        playgroundSubmitCount += 1
        playgroundInput = ""
    }

    func resetPlaygroundStats() {
        copyCount = 0
        pasteCount = 0
        enterCount = 0
        screenshotCount = 0
        lastTriggeredLabel = nil
        playgroundInput = ""
        playgroundLastSubmitted = nil
        playgroundSubmitCount = 0
        refreshClipboardPreview()
    }

    func openPlaygroundWindow() {
        playgroundWindowController.show(model: self)
    }

    func refreshAccessibilityStatus() {
        isAccessibilityTrusted = AccessibilityInspector.isTrusted()
    }

    func requestAccessibilityPermission() {
        AccessibilityInspector.requestPermission()
        refreshAccessibilityStatus()
        startTrustPollingIfNeeded()
    }

    func openAccessibilitySettings() {
        AccessibilityInspector.openSystemSettings()
        startTrustPollingIfNeeded()
    }

    func reconnectTrackpad() {
        let count = multitouchManager.restart { [weak self] contacts, timestamp in
            self?.handleMultitouchFrame(contacts: contacts, timestamp: timestamp)
        }
        applyDeviceStartResult(count, reason: "Переподключение трекпада")
    }

    func quitApp() {
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
            self.wakeObserver = nil
        }
        if let appActivateObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(appActivateObserver)
            self.appActivateObserver = nil
        }
        trustPollTask?.cancel()
        multitouchManager.stop()
        mouseTracker.stop()
        NSApp.terminate(nil)
    }

    // MARK: - Private

    private func updateVisualizerPublishing() {
        let active = isPopoverVisible || isPlaygroundWindowOpen
        processor.setPublishVisualizer(active)
        if !active {
            liveTouches = []
        }
    }

    private func startServices() {
        refreshAccessibilityStatus()
        AccessibilityInspector.enableManualAccessibilityForFrontmostApp()
        mouseTracker.start()

        let count = multitouchManager.start { [weak self] contacts, timestamp in
            self?.handleMultitouchFrame(contacts: contacts, timestamp: timestamp)
        }
        applyDeviceStartResult(count, reason: "Запуск сервиса")
    }

    private func applyDeviceStartResult(_ count: Int32, reason: String) {
        if count < 0 {
            frameworkLoaded = false
            connectedTrackpadCount = 0
            appendLog("\(reason): ошибка MultitouchSupport")
        } else {
            frameworkLoaded = true
            connectedTrackpadCount = count
            appendLog("\(reason): трекпадов \(count)")
        }
    }

    private func observeSystemWake() {
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(1))
                self?.reconnectTrackpad()
            }
        }
    }

    private func observeFrontmostAppChanges() {
        appActivateObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.mouseTracker.clearRecentSelection()
                AccessibilityInspector.enableManualAccessibilityForFrontmostApp()
            }
        }
    }

    private func startTrustPollingIfNeeded() {
        guard !isAccessibilityTrusted else { return }
        trustPollTask?.cancel()
        trustPollTask = Task { @MainActor [weak self] in
            for _ in 0..<120 {
                try? await Task.sleep(for: .seconds(1))
                guard let self, !Task.isCancelled else { return }
                self.refreshAccessibilityStatus()
                if self.isAccessibilityTrusted {
                    self.mouseTracker.restart()
                    AccessibilityInspector.enableManualAccessibilityForFrontmostApp()
                    self.appendLog("Доступ Accessibility выдан")
                    return
                }
            }
        }
    }

    private func syncRecognizerConfig() {
        let config = RecognizerConfig(
            maxTapDuration: maxTapDurationMs / 1000.0,
            maxInterTapInterval: maxInterTapIntervalMs / 1000.0,
            activeZone: activeZone
        )
        processor.updateConfig(config)
    }

    private nonisolated func handleMultitouchFrame(contacts: [TouchContact], timestamp: Double) {
        mouseTracker.pollHardwareButtonState()
        let result = processor.process(contacts: contacts, timestamp: timestamp)
        guard result.event != nil || result.visualizerContacts != nil else { return }

        Task { @MainActor [weak self] in
            guard let self else { return }
            self.currentPhase = result.phase
            if let visualContacts = result.visualizerContacts {
                self.liveTouches = visualContacts
            }
            if let event = result.event {
                await self.handleGestureEvent(event)
            }
        }
    }

    private func scheduleClipboardPreviewRefresh() {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(120))
            self?.refreshClipboardPreview()
        }
    }

    private func handleGestureEvent(_ event: GestureEvent) async {
        switch event {
        case .firstTapDetected:
            break

        case .enterTriggered:
            guard isEnabled, enterGestureEnabled else { return }
            refreshAccessibilityStatus()
            guard isAccessibilityTrusted else {
                appendLog("Жест Enter распознан, но нет прав Accessibility")
                return
            }

            ShortcutSender.sendReturn()
            enterCount += 1
            lastTriggeredLabel = "↩ Enter"

            if hapticFeedback {
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }
            if showHUD {
                hudController.showEnter()
            }
            appendLog("↩ Enter · 2 пальца + 2 удара 3-м")

        case .screenshotTriggered:
            guard isEnabled, screenshotGestureEnabled else { return }
            refreshAccessibilityStatus()
            guard isAccessibilityTrusted else {
                appendLog("Жест скриншота распознан, но нет прав Accessibility")
                return
            }

            ShortcutSender.sendScreenshotAreaToClipboard()
            screenshotCount += 1
            lastTriggeredLabel = "⌖ Скриншот"

            if hapticFeedback {
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }
            if showHUD {
                hudController.showScreenshot()
            }
            appendLog("⌖ Скриншот · 3 пальца + 2 удара 4-м")

        case .doubleTapTriggered:
            guard isEnabled else { return }
            refreshAccessibilityStatus()
            guard isAccessibilityTrusted else {
                appendLog("Жест распознан, но нет прав Accessibility")
                return
            }

            let ax = AccessibilityInspector.inspectFocusedElement()
            let mouse = mouseTracker.snapshot()

            let context = ActionContext(
                mode: mode,
                selectionState: ax.selectionState,
                isFocusedElementEditable: ax.isEditable,
                isFocusedImage: ax.isFocusedImage,
                isHoveringImage: ax.isHoveringImage,
                isLeftMouseCurrentlyDown: mouse.isLeftMouseDown,
                isActiveDrag: mouse.isActiveDrag,
                secondsSinceSelectionMouseGesture: mouse.secondsSinceSelection
            )
            let decision = ActionDecider.decide(context)

            let roleSuffix = ax.role.map { " (\($0))" } ?? ""
            guard decision.action != .none else {
                appendLog("Пропуск: \(decision.reason)\(roleSuffix)")
                return
            }

            if decision.action == .copyHoveredImage {
                let copied = await AccessibilityInspector.copyHoveredImageViaContextMenu()
                if copied {
                    copyCount += 1
                    lastTriggeredLabel = "🖼 Фото"
                    scheduleClipboardPreviewRefresh()
                    if hapticFeedback {
                        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                    }
                    if showHUD {
                        hudController.show(action: .copyHoveredImage)
                    }
                    appendLog("🖼 Фото скопировано (наведение)")
                } else {
                    appendLog("Пропуск: не удалось скопировать фото")
                }
                return
            }

            if decision.action == .copy {
                let beforeSnapshot = ClipboardSnapshot.capture()
                await ShortcutSender.send(.copy, releaseMouseFirst: decision.shouldReleaseMouseFirst)
                try? await Task.sleep(for: .milliseconds(120))

                let outcome = ClipboardGuard.evaluateCopyResult(before: beforeSnapshot)
                switch outcome {
                case .unchanged:
                    appendLog("Пропуск: ничего не выделено\(roleSuffix)")
                    return
                case .emptyRestored:
                    appendLog("Отмена: пустой текст — буфер сохранён\(roleSuffix)")
                    return
                case .copied:
                    mouseTracker.clearRecentSelection()
                    copyCount += 1
                    lastTriggeredLabel = "⌘C"
                    refreshClipboardPreview()
                }
            } else {
                await ShortcutSender.send(decision.action, releaseMouseFirst: decision.shouldReleaseMouseFirst)
                if decision.action == .paste {
                    pasteCount += 1
                    lastTriggeredLabel = "⌘V"
                }
            }

            if hapticFeedback {
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }

            if showHUD {
                hudController.show(action: decision.action)
            }

            let shortCmd = decision.action == .copy ? "⌘C" : "⌘V"
            appendLog("\(shortCmd) · \(decision.reason)\(roleSuffix)")
        }
    }

    private func appendLog(_ message: String) {
        recentLogs.insert(LogEntry(timestamp: Date(), message: message), at: 0)
        if recentLogs.count > 8 {
            recentLogs.removeLast(recentLogs.count - 8)
        }
    }
}
