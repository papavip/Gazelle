import AppKit
import UniformTypeIdentifiers

@MainActor
class ImageContentView: NSView {
    private let imageView: NSImageView
    let navigator = ImageNavigator()

    // ズーム: 0 = フィットモード, >0 = 実際の倍率
    private var zoomScale: CGFloat = 0

    override init(frame: NSRect) {
        imageView = NSImageView(frame: NSRect(origin: .zero, size: frame.size))
        imageView.imageScaling = .scaleProportionallyDown
        imageView.imageAlignment = .alignCenter
        imageView.imageFrameStyle = .none
        imageView.isEditable = false

        super.init(frame: frame)

        addSubview(imageView)
        imageView.unregisterDraggedTypes()
        wantsLayer = true
        layer?.masksToBounds = true

        let savedColor = Self.loadBackgroundColor() ?? .black
        layer?.backgroundColor = savedColor.cgColor

        registerForDraggedTypes([.fileURL])
        setupNavigatorCallbacks()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError()
    }

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.makeFirstResponder(self)
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        updateImageLayout()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas {
            removeTrackingArea(area)
        }
        addTrackingArea(NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect],
            owner: self
        ))
    }

    // MARK: - Navigator Callbacks

    private func setupNavigatorCallbacks() {
        navigator.onImageChanged = { [weak self] url, image in
            guard let self else { return }
            self.imageView.image = image
            self.zoomScale = 0
            self.updateImageLayout()
            self.window?.title = url.path
        }
        navigator.onSearchStateChanged = { [weak self] state in
            guard let self else { return }
            switch state {
            case .searching:
                self.window?.title = "検索中..."
            case .notFound:
                self.window?.title = self.navigator.currentURL?.path ?? "Gazelle"
            case .idle:
                break
            }
        }
    }

    // MARK: - Public API

    func loadImage(from url: URL) {
        navigator.load(url: url)
        window?.makeFirstResponder(self)
    }

    func loadFolder(_ url: URL) {
        navigator.loadFolder(url: url)
        window?.makeFirstResponder(self)
    }

    func revealInFinder() {
        guard let url = navigator.currentURL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    // MARK: - Zoom

    private func calculateFitScale() -> CGFloat {
        guard let image = imageView.image else { return 1.0 }
        let viewSize = bounds.size
        let imageSize = image.size
        guard imageSize.width > 0, imageSize.height > 0 else { return 1.0 }
        let scaleToFit = min(viewSize.width / imageSize.width, viewSize.height / imageSize.height)
        return min(scaleToFit, 1.0)
    }

    private func zoomBy(factor: CGFloat) {
        if zoomScale <= 0 {
            zoomScale = calculateFitScale()
        }
        zoomScale = min(max(zoomScale * factor, 0.05), 20.0)

        if zoomScale <= calculateFitScale() {
            zoomScale = 0
        }
        updateImageLayout()
    }

    private func resetZoom() {
        zoomScale = 0
        updateImageLayout()
    }

    private func updateImageLayout() {
        guard imageView.image != nil else { return }

        if zoomScale <= 0 {
            imageView.imageScaling = .scaleProportionallyDown
            imageView.imageAlignment = .alignCenter
            imageView.frame = bounds
        } else {
            imageView.imageScaling = .scaleProportionallyUpOrDown
            updateZoomedFrame()
        }
    }

    private func updateZoomedFrame() {
        guard zoomScale > 0, let image = imageView.image else { return }

        let viewSize = bounds.size
        let displaySize = NSSize(
            width: image.size.width * zoomScale,
            height: image.size.height * zoomScale
        )

        let mouseInView: NSPoint
        if let window = window {
            mouseInView = convert(window.mouseLocationOutsideOfEventStream, from: nil)
        } else {
            mouseInView = NSPoint(x: viewSize.width / 2, y: viewSize.height / 2)
        }

        var origin = NSPoint.zero

        if displaySize.width > viewSize.width {
            let ratio = min(max(mouseInView.x / viewSize.width, 0), 1)
            origin.x = -ratio * (displaySize.width - viewSize.width)
        } else {
            origin.x = (viewSize.width - displaySize.width) / 2
        }

        if displaySize.height > viewSize.height {
            let ratio = min(max(mouseInView.y / viewSize.height, 0), 1)
            origin.y = -ratio * (displaySize.height - viewSize.height)
        } else {
            origin.y = (viewSize.height - displaySize.height) / 2
        }

        imageView.frame = NSRect(origin: origin, size: displaySize)
    }

    // MARK: - Background Color

    func showBackgroundColorPicker() {
        let panel = NSColorPanel.shared
        panel.color = NSColor(cgColor: layer?.backgroundColor ?? CGColor.black) ?? .black
        panel.setTarget(self)
        panel.setAction(#selector(backgroundColorChanged(_:)))
        panel.makeKeyAndOrderFront(nil)
    }

    @objc private func backgroundColorChanged(_ sender: NSColorPanel) {
        let color = sender.color
        layer?.backgroundColor = color.cgColor
        window?.backgroundColor = color
        Self.saveBackgroundColor(color)
    }

    private static func saveBackgroundColor(_ color: NSColor) {
        guard let data = try? NSKeyedArchiver.archivedData(
            withRootObject: color, requiringSecureCoding: true
        ) else { return }
        UserDefaults.standard.set(data, forKey: "backgroundColor")
    }

    private static func loadBackgroundColor() -> NSColor? {
        guard let data = UserDefaults.standard.data(forKey: "backgroundColor") else { return nil }
        return try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: data)
    }

    // MARK: - Key Events

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 124: // → 次の画像
            navigator.showNext()
        case 123: // ← 前の画像
            navigator.showPrevious()
        case 126: // ↑ 前のフォルダ
            navigator.showPreviousFolder()
        case 125: // ↓ 次のフォルダ
            navigator.showNextFolder()
        case 24: // + ズームイン
            zoomBy(factor: 1.25)
        case 27: // - ズームアウト
            zoomBy(factor: 1 / 1.25)
        default:
            switch event.charactersIgnoringModifiers {
            case "b":
                showBackgroundColorPicker()
            case "e":
                revealInFinder()
            case "f":
                resetZoom()
            default:
                super.keyDown(with: event)
            }
        }
    }

    // MARK: - Mouse Events

    override func scrollWheel(with event: NSEvent) {
        if event.modifierFlags.contains(.command) {
            // Cmd+スクロール: ズーム
            let delta = event.scrollingDeltaY
            guard abs(delta) > 0.5 else { return }
            zoomBy(factor: delta > 0 ? 1.1 : 1 / 1.1)
        } else {
            // 通常スクロール: 画像送り
            let delta = event.scrollingDeltaY
            guard abs(delta) > 0.5 else { return }
            if delta < 0 {
                navigator.showNext()
            } else {
                navigator.showPrevious()
            }
        }
    }

    override func mouseMoved(with event: NSEvent) {
        if zoomScale > 0 {
            updateZoomedFrame()
        }
    }

    // MARK: - Drag & Drop

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        guard imageURL(from: sender) != nil else { return [] }
        return .copy
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        guard let url = imageURL(from: sender) else { return false }
        loadImage(from: url)
        return true
    }

    private func imageURL(from info: any NSDraggingInfo) -> URL? {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [
            .urlReadingContentsConformToTypes: [UTType.image.identifier]
        ]
        guard let urls = info.draggingPasteboard.readObjects(
            forClasses: [NSURL.self],
            options: options
        ) as? [URL] else {
            return nil
        }
        return urls.first
    }
}
