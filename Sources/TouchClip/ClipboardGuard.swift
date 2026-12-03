import AppKit
import Foundation
import TouchClipCore

@MainActor
final class ClipboardSnapshot {
    let changeCount: Int
    let items: [[(NSPasteboard.PasteboardType, Data)]]

    private init(changeCount: Int, items: [[(NSPasteboard.PasteboardType, Data)]]) {
        self.changeCount = changeCount
        self.items = items
    }

    static func capture(from pasteboard: NSPasteboard = .general) -> ClipboardSnapshot {
        let count = pasteboard.changeCount
        var capturedItems: [[(NSPasteboard.PasteboardType, Data)]] = []

        if let pbItems = pasteboard.pasteboardItems {
            for pbItem in pbItems {
                var pairs: [(NSPasteboard.PasteboardType, Data)] = []
                for type in pbItem.types {
                    if let data = pbItem.data(forType: type) {
                        pairs.append((type, data))
                    }
                }
                if !pairs.isEmpty {
                    capturedItems.append(pairs)
                }
            }
        }

        return ClipboardSnapshot(changeCount: count, items: capturedItems)
    }

    func restore(to pasteboard: NSPasteboard = .general) {
        pasteboard.clearContents()
        guard !items.isEmpty else { return }

        var newItems: [NSPasteboardItem] = []
        for pairs in items {
            let pbItem = NSPasteboardItem()
            for (type, data) in pairs {
                pbItem.setData(data, forType: type)
            }
            newItems.append(pbItem)
        }
        pasteboard.writeObjects(newItems)
    }
}

enum ClipboardGuard {
    enum CopyOutcome {
        case copied
        case unchanged
        case emptyRestored
    }

    @MainActor
    static func evaluateCopyResult(
        before snapshot: ClipboardSnapshot,
        pasteboard: NSPasteboard = .general
    ) -> CopyOutcome {
        if pasteboard.changeCount == snapshot.changeCount {
            return .unchanged
        }

        let text = pasteboard.string(forType: .string)
        let hasImage = (NSImage(pasteboard: pasteboard) != nil)
        let hasFileURL = (pasteboard.data(forType: .fileURL) != nil)

        if !ClipboardContentValidator.isMeaningful(text: text, hasImage: hasImage, hasFileURL: hasFileURL) {
            snapshot.restore(to: pasteboard)
            return .emptyRestored
        }

        return .copied
    }
}
