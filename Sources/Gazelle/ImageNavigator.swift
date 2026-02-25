import AppKit

/// 画像ナビゲーションの状態管理（フォルダ内・フォルダ間）
@MainActor
class ImageNavigator {
    private(set) var currentURL: URL?
    private(set) var currentFolderURL: URL?
    private(set) var imageURLs: [URL] = []
    private(set) var currentIndex: Int = 0
    private var folderSearchTask: Task<Void, Never>?

    /// 画像の変更を通知するコールバック
    var onImageChanged: ((URL, NSImage) -> Void)?
    /// フォルダ探索状態の通知
    var onSearchStateChanged: ((SearchState) -> Void)?

    enum SearchState {
        case idle
        case searching
        case notFound
    }

    // MARK: - Load

    func load(url: URL) {
        guard let image = NSImage(contentsOf: url) else { return }
        folderSearchTask?.cancel()
        currentURL = url
        let folder = url.deletingLastPathComponent()
        currentFolderURL = folder
        imageURLs = FolderScanner.imageFiles(in: folder)
        currentIndex = imageURLs.firstIndex(of: url) ?? 0
        onImageChanged?(url, image)
    }

    func loadFolder(url: URL) {
        folderSearchTask?.cancel()
        let images = FolderScanner.imageFiles(in: url)
        guard !images.isEmpty else { return }
        currentFolderURL = url
        imageURLs = images
        currentIndex = 0
        showCurrent()
    }

    // MARK: - Image Navigation

    func showNext() {
        guard imageURLs.count > 1 else { return }
        currentIndex = (currentIndex + 1) % imageURLs.count
        showCurrent()
    }

    func showPrevious() {
        guard imageURLs.count > 1 else { return }
        currentIndex = (currentIndex - 1 + imageURLs.count) % imageURLs.count
        showCurrent()
    }

    private func showCurrent() {
        let url = imageURLs[currentIndex]
        guard let image = NSImage(contentsOf: url) else { return }
        currentURL = url
        onImageChanged?(url, image)
    }

    // MARK: - Folder Navigation (async)

    func showNextFolder() {
        guard let folder = currentFolderURL else { return }
        folderSearchTask?.cancel()
        onSearchStateChanged?(.searching)

        folderSearchTask = Task.detached {
            let result = FolderScanner.nextFolderWithImages(after: folder)
            let images = result.flatMap { FolderScanner.imageFiles(in: $0) } ?? []
            await MainActor.run { [weak self] in
                guard let self, !Task.isCancelled else { return }
                if let next = result, !images.isEmpty {
                    self.currentFolderURL = next
                    self.imageURLs = images
                    self.currentIndex = 0
                    self.showCurrent()
                } else {
                    self.onSearchStateChanged?(.notFound)
                }
            }
        }
    }

    func showPreviousFolder() {
        guard let folder = currentFolderURL else { return }
        folderSearchTask?.cancel()
        onSearchStateChanged?(.searching)

        folderSearchTask = Task.detached {
            let result = FolderScanner.previousFolderWithImages(before: folder)
            let images = result.flatMap { FolderScanner.imageFiles(in: $0) } ?? []
            await MainActor.run { [weak self] in
                guard let self, !Task.isCancelled else { return }
                if let prev = result, !images.isEmpty {
                    self.currentFolderURL = prev
                    self.imageURLs = images
                    self.currentIndex = images.count - 1
                    self.showCurrent()
                } else {
                    self.onSearchStateChanged?(.notFound)
                }
            }
        }
    }
}
