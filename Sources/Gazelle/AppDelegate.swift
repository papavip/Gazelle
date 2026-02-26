import AppKit
import UniformTypeIdentifiers

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    private var cascadePoint: NSPoint = .zero
    private var didOpenFileOnLaunch = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenu()
        // openFile が起動時に先に呼ばれた場合はウィンドウ作成をスキップ
        if !didOpenFileOnLaunch {
            let window = createWindow(autosave: true)
            window.makeKeyAndOrderFront(nil)
        }
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    // macOS がファイルを開くよう要求したとき（ダブルクリック等）
    func application(_ sender: NSApplication, openFile filename: String) -> Bool {
        let url = URL(fileURLWithPath: filename)

        if let contentView = activeContentView(), contentView.navigator.currentURL != nil {
            // 既存ウィンドウに画像が表示されていたら新しいウィンドウで開く
            let window = createWindow(autosave: false)
            (window.contentView as! ImageContentView).loadImage(from: url)
            window.makeKeyAndOrderFront(nil)
        } else if let contentView = activeContentView() {
            // 空のウィンドウがあればそれを使う
            contentView.loadImage(from: url)
            contentView.window?.makeKeyAndOrderFront(nil)
        } else {
            // 起動時：まだウィンドウがない（applicationDidFinishLaunching より先に呼ばれる）
            didOpenFileOnLaunch = true
            setupMenu()
            let window = createWindow(autosave: true)
            (window.contentView as! ImageContentView).loadImage(from: url)
            window.makeKeyAndOrderFront(nil)
        }
        return true
    }

    // MARK: - Window

    /// アクティブウィンドウの ImageContentView を返す
    private func activeContentView() -> ImageContentView? {
        if let keyWindow = NSApp.keyWindow,
           let contentView = keyWindow.contentView as? ImageContentView {
            return contentView
        }
        for window in NSApp.windows {
            if let contentView = window.contentView as? ImageContentView {
                return contentView
            }
        }
        return nil
    }

    @discardableResult
    private func createWindow(autosave: Bool) -> NSWindow {
        let contentRect = NSRect(x: 0, y: 0, width: 800, height: 600)
        let window = NSWindow(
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

        if autosave {
            window.setFrameAutosaveName("GazelleMainWindow")
            if !window.setFrameUsingName("GazelleMainWindow") {
                window.center()
            }
        } else {
            // 既存ウィンドウのサイズを引き継いでカスケード配置
            if let keyWindow = NSApp.keyWindow {
                window.setFrame(NSRect(origin: .zero, size: keyWindow.frame.size), display: false)
            }
            cascadePoint = window.cascadeTopLeft(from: cascadePoint)
        }

        let contentView = ImageContentView(frame: contentRect)
        window.contentView = contentView

        // タイトルバーにアプリアイコンを表示
        let accessory = NSTitlebarAccessoryViewController()
        let iconContainer = NSView(frame: NSRect(x: 0, y: 0, width: 28, height: 22))
        let iconView = NSImageView()
        iconView.image = Self.makeAppIcon(size: 20)
        iconView.imageScaling = .scaleProportionallyDown
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconContainer.addSubview(iconView)
        NSLayoutConstraint.activate([
            iconView.centerYAnchor.constraint(equalTo: iconContainer.centerYAnchor),
            iconView.leadingAnchor.constraint(equalTo: iconContainer.leadingAnchor, constant: 4),
            iconView.widthAnchor.constraint(equalToConstant: 20),
            iconView.heightAnchor.constraint(equalToConstant: 20),
        ])
        accessory.view = iconContainer
        accessory.layoutAttribute = .leading
        window.addTitlebarAccessoryViewController(accessory)

        return window
    }

    private static func makeAppIcon(size: CGFloat) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            // 青グラデーション背景（角丸）
            let path = NSBezierPath(roundedRect: rect, xRadius: size * 0.2, yRadius: size * 0.2)
            let gradient = NSGradient(
                starting: NSColor(red: 0.2, green: 0.5, blue: 1.0, alpha: 1.0),
                ending: NSColor(red: 0.1, green: 0.3, blue: 0.8, alpha: 1.0)
            )
            gradient?.draw(in: path, angle: -90)

            // 白い "G"
            let fontSize = size * 0.65
            let font = NSFont.systemFont(ofSize: fontSize, weight: .bold)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: NSColor.white,
            ]
            let str = "G" as NSString
            let strSize = str.size(withAttributes: attrs)
            let point = NSPoint(
                x: (size - strSize.width) / 2,
                y: (size - strSize.height) / 2
            )
            str.draw(at: point, withAttributes: attrs)
            return true
        }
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
        activeContentView()?.revealInFinder()
    }

    @objc func showBackgroundColor(_ sender: Any?) {
        activeContentView()?.showBackgroundColorPicker()
    }

    @objc func openFile(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        guard panel.runModal() == .OK, let url = panel.url else { return }
        activeContentView()?.loadImage(from: url)
    }

    @objc func openFolder(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false

        guard panel.runModal() == .OK, let url = panel.url else { return }
        activeContentView()?.loadFolder(url)
    }
}
