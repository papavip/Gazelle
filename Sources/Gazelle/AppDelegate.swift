import AppKit
import UniformTypeIdentifiers

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow!
    private var imageContentView: ImageContentView!

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenu()
        setupWindow()
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    // macOS がファイルを開くよう要求したとき（デフォルトアプリとして設定時）
    func application(_ sender: NSApplication, openFile filename: String) -> Bool {
        let url = URL(fileURLWithPath: filename)
        imageContentView.loadImage(from: url)
        window.makeKeyAndOrderFront(nil)
        return true
    }

    // MARK: - Window

    private func setupWindow() {
        let contentRect = NSRect(x: 0, y: 0, width: 800, height: 600)
        window = NSWindow(
            contentRect: contentRect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Gazelle"
        window.isReleasedWhenClosed = false
        if let data = UserDefaults.standard.data(forKey: "backgroundColor"),
           let color = try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: data) {
            window.backgroundColor = color
        } else {
            window.backgroundColor = .black
        }
        window.setFrameAutosaveName("GazelleMainWindow")

        // 保存されたフレームがなければ中央に配置
        if !window.setFrameUsingName("GazelleMainWindow") {
            window.center()
        }

        imageContentView = ImageContentView(frame: contentRect)
        window.contentView = imageContentView

        window.makeKeyAndOrderFront(nil)
    }

    // MARK: - Menu

    private func setupMenu() {
        let mainMenu = NSMenu()

        // App menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Gazelle について",
                        action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
                        keyEquivalent: "")
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: "Gazelle を終了",
                        action: #selector(NSApplication.terminate(_:)),
                        keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // File menu
        let fileMenuItem = NSMenuItem()
        let fileMenu = NSMenu(title: "ファイル")
        fileMenu.addItem(withTitle: "開く…",
                         action: #selector(openFile(_:)),
                         keyEquivalent: "o")
        fileMenu.addItem(withTitle: "フォルダを開く…",
                         action: #selector(openFolder(_:)),
                         keyEquivalent: "O")
        fileMenu.addItem(withTitle: "Finder で表示",
                         action: #selector(revealInFinder(_:)),
                         keyEquivalent: "e")
        fileMenuItem.submenu = fileMenu
        mainMenu.addItem(fileMenuItem)

        // View menu
        let viewMenuItem = NSMenuItem()
        let viewMenu = NSMenu(title: "表示")
        viewMenu.addItem(withTitle: "背景色…",
                         action: #selector(showBackgroundColor(_:)),
                         keyEquivalent: "b")
        viewMenuItem.submenu = viewMenu
        mainMenu.addItem(viewMenuItem)

        NSApp.mainMenu = mainMenu
    }

    // MARK: - Actions

    @objc func revealInFinder(_ sender: Any?) {
        imageContentView.revealInFinder()
    }

    @objc func showBackgroundColor(_ sender: Any?) {
        imageContentView.showBackgroundColorPicker()
    }

    @objc func openFile(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        guard panel.runModal() == .OK, let url = panel.url else { return }
        imageContentView.loadImage(from: url)
    }

    @objc func openFolder(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false

        guard panel.runModal() == .OK, let url = panel.url else { return }
        imageContentView.loadFolder(url)
    }
}
