import Foundation
import UniformTypeIdentifiers

/// フォルダスキャン・DFS探索を行う純粋関数群
enum FolderScanner {

    /// フォルダ内の画像ファイルを自然順で返す
    static func imageFiles(in folder: URL) -> [URL] {
        let fm = FileManager.default
        guard let contents = try? fm.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.contentTypeKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        return contents.filter { fileURL in
            guard let values = try? fileURL.resourceValues(forKeys: [.contentTypeKey]),
                  let type = values.contentType else { return false }
            // ドキュメント系は除外（PDF, EPS, SVG）
            if type.conforms(to: .pdf) || type.conforms(to: .svg)
                || type.conforms(to: UTType(filenameExtension: "eps") ?? .data) {
                return false
            }
            return type.conforms(to: .image)
        }.sorted {
            $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
        }
    }

    // MARK: - DFS Folder Search

    /// DFS順で次の画像フォルダを探す（サブフォルダ→兄弟→親の兄弟→…）
    static func nextFolderWithImages(after folder: URL) -> URL? {
        if let found = firstDescendantWithImages(of: folder) {
            return found
        }
        var current = folder
        while true {
            if Task.isCancelled { return nil }
            let parent = current.deletingLastPathComponent()
            if parent.path == current.path { return nil }
            let siblings = sortedSubfolders(of: parent)
            if let idx = siblings.firstIndex(where: { $0.path == current.path }) {
                for i in (idx + 1)..<siblings.count {
                    if Task.isCancelled { return nil }
                    if let found = firstFolderWithImages(in: siblings[i]) {
                        return found
                    }
                }
            }
            current = parent
        }
    }

    /// DFS逆順で前の画像フォルダを探す（前の兄弟の最深→親→…）
    static func previousFolderWithImages(before folder: URL) -> URL? {
        var current = folder
        while true {
            if Task.isCancelled { return nil }
            let parent = current.deletingLastPathComponent()
            if parent.path == current.path { return nil }
            let siblings = sortedSubfolders(of: parent)
            if let idx = siblings.firstIndex(where: { $0.path == current.path }) {
                for i in stride(from: idx - 1, through: 0, by: -1) {
                    if Task.isCancelled { return nil }
                    if let found = lastFolderWithImages(in: siblings[i]) {
                        return found
                    }
                }
            }
            if !imageFiles(in: parent).isEmpty {
                return parent
            }
            current = parent
        }
    }

    // MARK: - DFS Helpers

    private static func firstFolderWithImages(in folder: URL) -> URL? {
        if Task.isCancelled { return nil }
        if !imageFiles(in: folder).isEmpty { return folder }
        return firstDescendantWithImages(of: folder)
    }

    private static func firstDescendantWithImages(of folder: URL) -> URL? {
        for sub in sortedSubfolders(of: folder) {
            if Task.isCancelled { return nil }
            if let found = firstFolderWithImages(in: sub) {
                return found
            }
        }
        return nil
    }

    private static func lastFolderWithImages(in folder: URL) -> URL? {
        if Task.isCancelled { return nil }
        for sub in sortedSubfolders(of: folder).reversed() {
            if Task.isCancelled { return nil }
            if let found = lastFolderWithImages(in: sub) {
                return found
            }
        }
        if !imageFiles(in: folder).isEmpty { return folder }
        return nil
    }

    private static func sortedSubfolders(of folder: URL) -> [URL] {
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
}
