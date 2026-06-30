import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// The visible drop zone window. Lives in one screen corner; slides in/out
/// of view via NSWindow frame animation.
final class DropZonePanel: NSPanel {
    static let panelSize = CGSize(width: 140, height: 140)
    /// How many points of the panel are visible on-screen when revealed.
    static let exposedAmount: CGFloat = 88

    private let model: DropZoneModel
    private var containerView: DropZoneContainerView!

    /// Called after a successful drop. Argument is the dropped file URL.
    var onDropCompleted: ((URL, NSScreen) -> Void)?

    init(model: DropZoneModel) {
        self.model = model
        super.init(
            contentRect: NSRect(origin: .zero, size: Self.panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .statusBar
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        ignoresMouseEvents = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        let container = DropZoneContainerView(model: model)
        container.onDragEntered = { [weak self] in self?.model.isHovering = true }
        container.onDragExited = { [weak self] in self?.model.isHovering = false }
        container.onPerformDrop = { [weak self] url, screen in
            self?.model.isHovering = false
            self?.onDropCompleted?(url, screen)
        }
        contentView = container
        containerView = container
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func show(at corner: Corner, on screen: NSScreen, animated: Bool) {
        let frames = Self.frames(for: corner, on: screen)
        if !isVisible {
            setFrame(frames.hidden, display: false)
            orderFrontRegardless()
        }
        animateFrame(to: frames.revealed, animated: animated)
    }

    func hide(at corner: Corner, on screen: NSScreen, animated: Bool, completion: (() -> Void)? = nil) {
        let frames = Self.frames(for: corner, on: screen)
        animateFrame(to: frames.hidden, animated: animated) { [weak self] in
            self?.orderOut(nil)
            completion?()
        }
    }

    private func animateFrame(to target: NSRect, animated: Bool, completion: (() -> Void)? = nil) {
        guard animated else {
            setFrame(target, display: true)
            completion?()
            return
        }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.28
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            self.animator().setFrame(target, display: true)
        }, completionHandler: completion)
    }

    static func frames(for corner: Corner, on screen: NSScreen) -> (hidden: NSRect, revealed: NSRect) {
        let f = screen.visibleFrame
        let s = panelSize
        let exp = exposedAmount

        let revealed: NSRect
        let hidden: NSRect
        switch corner {
        case .topLeft:
            revealed = NSRect(x: f.minX - (s.width - exp), y: f.maxY - exp, width: s.width, height: s.height)
            hidden = NSRect(x: f.minX - s.width, y: f.maxY, width: s.width, height: s.height)
        case .topRight:
            revealed = NSRect(x: f.maxX - exp, y: f.maxY - exp, width: s.width, height: s.height)
            hidden = NSRect(x: f.maxX, y: f.maxY, width: s.width, height: s.height)
        case .bottomLeft:
            revealed = NSRect(x: f.minX - (s.width - exp), y: f.minY - (s.height - exp), width: s.width, height: s.height)
            hidden = NSRect(x: f.minX - s.width, y: f.minY - s.height, width: s.width, height: s.height)
        case .bottomRight:
            revealed = NSRect(x: f.maxX - exp, y: f.minY - (s.height - exp), width: s.width, height: s.height)
            hidden = NSRect(x: f.maxX, y: f.minY - s.height, width: s.width, height: s.height)
        }
        return (hidden: hidden, revealed: revealed)
    }
}

/// NSView that hosts the SwiftUI DropZoneView and implements NSDraggingDestination.
final class DropZoneContainerView: NSView {
    var onDragEntered: (() -> Void)?
    var onDragExited: (() -> Void)?
    var onPerformDrop: ((URL, NSScreen) -> Void)?

    private let hostingView: NSHostingView<DropZoneView>

    init(model: DropZoneModel) {
        hostingView = NSHostingView(rootView: DropZoneView(model: model))
        super.init(frame: .zero)
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(hostingView)
        NSLayoutConstraint.activate([
            hostingView.leadingAnchor.constraint(equalTo: leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: trailingAnchor),
            hostingView.topAnchor.constraint(equalTo: topAnchor),
            hostingView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        registerForDraggedTypes([.fileURL])
        // Mark as transparent so shadow follows the rounded rect of SwiftUI content.
        wantsLayer = true
        layer?.backgroundColor = .clear
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        if extractImageURL(from: sender) != nil {
            onDragEntered?()
            return .copy
        }
        return []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        onDragExited?()
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let url = extractImageURL(from: sender) else { return false }
        let screen = WallpaperService.screenUnderCursor()
        onPerformDrop?(url, screen)
        return true
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        extractImageURL(from: sender) != nil
    }

    private func extractImageURL(from sender: NSDraggingInfo) -> URL? {
        let pb = sender.draggingPasteboard
        let options: [NSPasteboard.ReadingOptionKey: Any] = [
            .urlReadingFileURLsOnly: true,
            .urlReadingContentsConformToTypes: [UTType.image.identifier]
        ]
        guard let urls = pb.readObjects(forClasses: [NSURL.self], options: options) as? [URL],
              let first = urls.first else {
            return nil
        }
        return first
    }
}
