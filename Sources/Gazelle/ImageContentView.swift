import AppKit
import UniformTypeIdentifiers

@MainActor
class ImageContentView: NSView {
    private let imageView: NSImageView
    private var currentURL: URL?
    private var currentFolderURL: URL?
    private var folderImageURLs: [URL] = []
    private var currentIndex: Int = 0

    override init(frame: NSRect) {
        imageView = NSImageView(frame: NSRect(origin: .zero, size: frame.size))
        imageView.imageScaling = .scaleProportionallyDown
        imageView.imageAlignment = .alignCenter
        imageView.imageFrameStyle = .none
        imageView.autoresizingMask = [.width, .height]
        imageView.isEditable = false

        super.init(frame: frame)

        addSubview(imageView)
        imageView.unregisterDraggedTypes()
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        registerForDraggedTypes([.fileURL])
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

    // MARK: - Image Loading

    func loadImage(from url: URL) {
        guard let image = NSImage(contentsOf: url) else { return }
        currentURL = url
        imageView.image = image
        window?.title = url.path
        scanFolder(containing: url)
        window?.makeFirstResponder(self)
    }

    private func scanFolder(containing url: URL) {
        let folder = url.deletingLastPathComponent()
        currentFolderURL = folder
        folderImageURLs = imageFiles(in: folder)
        currentIndex = folderImageURLs.firstIndex(of: url) ?? 0
    }

    private func imageFiles(in folder: URL) -> [URL] {
        let fm = FileManager.default
        guard let contents = try? fm.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.contentTypeKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        return contents.filter { fileURL in
            guard let values = try? fileURL.resourceValues(forKeys: [.contentTypeKey]),
                  let type = values.contentType else { return false }
            return type.conforms(to: .image)
        }.sorted {
            $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
        }
    }

    // MARK: - Navigation

    private func showNext() {
        guard folderImageURLs.count > 1 else { return }
        currentIndex = (currentIndex + 1) % folderImageURLs.count
        showCurrentImage()
    }

    private func showPrevious() {
        guard folderImageURLs.count > 1 else { return }
        currentIndex = (currentIndex - 1 + folderImageURLs.count) % folderImageURLs.count
        showCurrentImage()
    }

    private func showCurrentImage() {
        let url = folderImageURLs[currentIndex]
        guard let image = NSImage(contentsOf: url) else { return }
        currentURL = url
        imageView.image = image
        window?.title = url.path
    }

    // MARK: - Folder Navigation (DFS)

    private func showNextFolder() {
        guard let folder = currentFolderURL else { return }
        guard let next = nextFolderWithImages(after: folder) else { return }
        currentFolderURL = next
        folderImageURLs = imageFiles(in: next)
        currentIndex = 0
        showCurrentImage()
    }

    private func showPreviousFolder() {
        guard let folder = currentFolderURL else { return }
        guard let prev = previousFolderWithImages(before: folder) else { return }
        currentFolderURL = prev
        folderImageURLs = imageFiles(in: prev)
        currentIndex = folderImageURLs.count - 1
        showCurrentImage()
    }

    /// DFS順で次の画像フォルダを探す（サブフォルダ→兄弟→親の兄弟→…）
    private func nextFolderWithImages(after folder: URL) -> URL? {
        // まずサブフォルダに降りる
        if let found = firstDescendantWithImages(of: folder) {
            return found
        }
        // 兄弟→親の兄弟→…と遡る
        var current = folder
        while true {
            let parent = current.deletingLastPathComponent()
            if parent.path == current.path { return nil }
            let siblings = sortedSubfolders(of: parent)
            if let idx = siblings.firstIndex(where: { $0.path == current.path }) {
                for i in (idx + 1)..<siblings.count {
                    if let found = firstFolderWithImages(in: siblings[i]) {
                        return found
                    }
                }
            }
            current = parent
        }
    }

    /// DFS逆順で前の画像フォルダを探す（前の兄弟の最深→親→…）
    private func previousFolderWithImages(before folder: URL) -> URL? {
        var current = folder
        while true {
            let parent = current.deletingLastPathComponent()
            if parent.path == current.path { return nil }
            let siblings = sortedSubfolders(of: parent)
            if let idx = siblings.firstIndex(where: { $0.path == current.path }) {
                for i in stride(from: idx - 1, through: 0, by: -1) {
                    if let found = lastFolderWithImages(in: siblings[i]) {
                        return found
                    }
                }
            }
            // 親フォルダ自体に画像があるか
            if !imageFiles(in: parent).isEmpty {
                return parent
            }
            current = parent
        }
    }

    /// フォルダ自身を含め、DFS順で最初の画像フォルダを返す
    private func firstFolderWithImages(in folder: URL) -> URL? {
        if !imageFiles(in: folder).isEmpty { return folder }
        return firstDescendantWithImages(of: folder)
    }

    /// サブフォルダをDFS順で探索し、最初の画像フォルダを返す
    private func firstDescendantWithImages(of folder: URL) -> URL? {
        for sub in sortedSubfolders(of: folder) {
            if let found = firstFolderWithImages(in: sub) {
                return found
            }
        }
        return nil
    }

    /// フォルダ自身を含め、DFS逆順で最後の画像フォルダを返す
    private func lastFolderWithImages(in folder: URL) -> URL? {
        for sub in sortedSubfolders(of: folder).reversed() {
            if let found = lastFolderWithImages(in: sub) {
                return found
            }
        }
        if !imageFiles(in: folder).isEmpty { return folder }
        return nil
    }

    private func sortedSubfolders(of folder: URL) -> [URL] {
        let fm = FileManager.default
        guard let contents = try? fm.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        return contents.filter { url in
            guard let values = try? url.resourceValues(forKeys: [.isDirectoryKey]),
                  let isDir = values.isDirectory else { return false }
            return isDir
        }.sorted {
            $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
        }
    }

    // MARK: - Key Events

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 124: // → 次の画像
            showNext()
        case 123: // ← 前の画像
            showPrevious()
        case 126: // ↑ 前のフォルダ（末尾の画像）
            showPreviousFolder()
        case 125: // ↓ 次のフォルダ（先頭の画像）
            showNextFolder()
        default:
            super.keyDown(with: event)
        }
    }

    // MARK: - Mouse Events

    override func mouseDown(with event: NSEvent) {
        showNext()
    }

    override func scrollWheel(with event: NSEvent) {
        // deltaY: 下スクロール(負)=次、上スクロール(正)=前
        let delta = event.scrollingDeltaY
        guard abs(delta) > 0.5 else { return }
        if delta < 0 {
            showNext()
        } else {
            showPrevious()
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
