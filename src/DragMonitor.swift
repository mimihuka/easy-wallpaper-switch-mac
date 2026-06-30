import AppKit
import UniformTypeIdentifiers

final class DragMonitor {
    var onImageDragStarted: (() -> Void)?
    var onDragEnded: (() -> Void)?

    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var isShowing = false
    /// changeCount of the drag pasteboard the last time we evaluated a new session.
    /// Window-drags don't bump this, so they're filtered out.
    private var lastDragChangeCount = NSPasteboard(name: .drag).changeCount

    func start() {
        guard globalMonitor == nil else { return }
        let mask: NSEvent.EventTypeMask = [.leftMouseDragged, .leftMouseUp]

        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            self?.handle(event)
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            self?.handle(event)
            return event
        }
    }

    func stop() {
        if let g = globalMonitor { NSEvent.removeMonitor(g); globalMonitor = nil }
        if let l = localMonitor { NSEvent.removeMonitor(l); localMonitor = nil }
    }

    /// Called by DropZonePanel after a successful drop so we don't fire onDragEnded.
    func markHandled() {
        isShowing = false
    }

    private func handle(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDragged:
            let pb = NSPasteboard(name: .drag)
            let cc = pb.changeCount
            guard cc != lastDragChangeCount else { return }
            lastDragChangeCount = cc
            if !isShowing, Self.pasteboardHasImage(pb) {
                isShowing = true
                onImageDragStarted?()
            }
        case .leftMouseUp:
            if isShowing {
                isShowing = false
                onDragEnded?()
            }
        default: break
        }
    }

    private static func pasteboardHasImage(_ pb: NSPasteboard) -> Bool {
        guard let items = pb.pasteboardItems else { return false }
        for item in items {
            if let urlString = item.string(forType: .fileURL),
               let url = URL(string: urlString),
               let type = (try? url.resourceValues(forKeys: [.contentTypeKey]).contentType),
               type.conforms(to: .image) {
                return true
            }
        }
        return false
    }
}
