import AppKit

class AppDelegate: NSObject, NSApplicationDelegate, NSTextViewDelegate, NSWindowDelegate, NSMenuDelegate {
    var window: NSWindow!
    var textView: NSTextView!
    private var saveTimer: Timer?

    private enum Key {
        static let appearance = "PadAppearance"   // "system" | "dark" | "light"
        static let floating   = "PadFloating"
        static let translucent = "PadTranslucent"
        static let fontSize   = "PadFontSize"
    }
    private let defaults = UserDefaults.standard

    private static let supportDir: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Pad", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()
    private static let historyDir: URL = {
        let dir = supportDir.appendingPathComponent("history", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()
    private static let maxSnapshots = 50
    private static let snapshotInterval: TimeInterval = 600
    private var lastSavedText = ""
    private var lastSnapshotDate = Date.distantPast

    private static let fileURL = supportDir.appendingPathComponent("pad.txt")

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        buildMenu()

        let scroll = NSTextView.scrollableTextView()
        textView = scroll.documentView as? NSTextView
        textView.delegate = self
        textView.isRichText = false
        textView.allowsUndo = true
        textView.usesFindBar = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        applyFontSize()
        textView.textContainerInset = NSSize(width: 8, height: 8)
        textView.string = (try? String(contentsOf: Self.fileURL, encoding: .utf8)) ?? ""
        lastSavedText = textView.string

        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 420),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Pad"
        window.contentView = scroll
        window.delegate = self
        window.isReleasedWhenClosed = false
        if !window.setFrameUsingName("PadWindow") { window.center() }
        window.setFrameAutosaveName("PadWindow")
        applyAppearance()
        applyFloating()
        applyTranslucent()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(textView)
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: - Persistence

    func textDidChange(_ notification: Notification) {
        saveTimer?.invalidate()
        saveTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { [weak self] _ in
            self?.save()
        }
    }

    private func save() {
        saveTimer?.invalidate()
        saveTimer = nil
        let new = textView.string
        if new != lastSavedText {
            // Keep the old text if the pad shrank a lot, or it has been a while.
            let shrank = new.utf16.count < lastSavedText.utf16.count / 2
            if shrank || Date().timeIntervalSince(lastSnapshotDate) > Self.snapshotInterval {
                snapshot(lastSavedText)
            }
        }
        try? new.write(to: Self.fileURL, atomically: true, encoding: .utf8)
        lastSavedText = new
    }

    // MARK: - History

    private static let snapshotNameFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyyMMdd-HHmmss-SSS"
        return df
    }()

    /// Snapshot files, newest first.
    private func historyFiles() -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: Self.historyDir, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "txt" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    private func snapshot(_ text: String) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let files = historyFiles()
        if let latest = files.first,
           (try? String(contentsOf: latest, encoding: .utf8)) == text { return }
        let name = Self.snapshotNameFormatter.string(from: Date()) + ".txt"
        try? text.write(to: Self.historyDir.appendingPathComponent(name), atomically: true, encoding: .utf8)
        lastSnapshotDate = Date()
        for old in files.dropFirst(Self.maxSnapshots - 1) {
            try? FileManager.default.removeItem(at: old)
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let files = historyFiles()
        if files.isEmpty {
            menu.addItem(NSMenuItem(title: "No History Yet", action: nil, keyEquivalent: ""))
            return
        }
        let df = DateFormatter()
        df.dateFormat = "MMM d, h:mm a"
        for url in files {
            let name = url.deletingPathExtension().lastPathComponent
            guard let date = Self.snapshotNameFormatter.date(from: name),
                  let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            let firstLine = text.split(whereSeparator: \.isNewline)
                .first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
                .map { String($0.trimmingCharacters(in: .whitespaces)) } ?? ""
            let preview = firstLine.count > 40 ? String(firstLine.prefix(40)) + "…" : firstLine
            let item = NSMenuItem(title: "\(df.string(from: date))  —  \(preview)",
                                  action: #selector(restoreSnapshot(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = url
            menu.addItem(item)
        }
    }

    @objc private func restoreSnapshot(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL,
              let text = try? String(contentsOf: url, encoding: .utf8) else { return }
        snapshot(textView.string) // keep what is on the pad now
        let full = NSRange(location: 0, length: textView.string.utf16.count)
        guard textView.shouldChangeText(in: full, replacementString: text) else { return }
        textView.replaceCharacters(in: full, with: text)
        textView.didChangeText()
    }

    func applicationWillTerminate(_ notification: Notification) { save() }
    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { window.makeKeyAndOrderFront(nil) }
        return true
    }

    // MARK: - Menu

    private func buildMenu() {
        let main = NSMenu()

        func add(_ title: String, _ items: [NSMenuItem]) {
            let item = NSMenuItem()
            let menu = NSMenu(title: title)
            items.forEach { menu.addItem($0) }
            item.submenu = menu
            main.addItem(item)
        }
        func mi(_ title: String, _ action: Selector?, _ key: String = "",
                _ mods: NSEvent.ModifierFlags = .command) -> NSMenuItem {
            let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
            i.keyEquivalentModifierMask = mods
            return i
        }

        func viewItem(_ title: String, _ action: Selector, _ key: String = "",
                      _ mods: NSEvent.ModifierFlags = .command) -> NSMenuItem {
            let i = mi(title, action, key, mods)
            i.target = self
            return i
        }
        let historyItem = NSMenuItem(title: "Restore from History", action: nil, keyEquivalent: "")
        let historyMenu = NSMenu(title: "Restore from History")
        historyMenu.delegate = self
        historyItem.submenu = historyMenu

        add("Pad", [
            viewItem("About Pad", #selector(showAbout)),
            .separator(),
            mi("Hide Pad", #selector(NSApplication.hide(_:)), "h"),
            .separator(),
            mi("Quit Pad", #selector(NSApplication.terminate(_:)), "q"),
        ])
        add("Edit", [
            mi("Undo", Selector(("undo:")), "z"),
            mi("Redo", Selector(("redo:")), "z", [.command, .shift]),
            .separator(),
            mi("Cut", #selector(NSText.cut(_:)), "x"),
            mi("Copy", #selector(NSText.copy(_:)), "c"),
            mi("Paste", #selector(NSText.paste(_:)), "v"),
            mi("Select All", #selector(NSText.selectAll(_:)), "a"),
            .separator(),
            mi("Find…", #selector(NSResponder.performTextFinderAction(_:)), "f"),
            .separator(),
            mi("Clear", #selector(clearAll), "k"),
            historyItem,
        ])
        add("View", [
            viewItem("System Appearance", #selector(setSystem)),
            viewItem("Dark Mode", #selector(setDark)),
            viewItem("Light Mode", #selector(setLight)),
            .separator(),
            viewItem("Bigger", #selector(fontBigger), "+"),
            viewItem("Smaller", #selector(fontSmaller), "-"),
            viewItem("Actual Size", #selector(fontReset), "0"),
            .separator(),
            viewItem("Always on Top", #selector(toggleFloating), "t", [.command, .option]),
            viewItem("Translucent", #selector(toggleTranslucent), "u", [.command, .option]),
        ])
        add("Window", [
            mi("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"),
            mi("Close", #selector(NSWindow.performClose(_:)), "w"),
        ])
        // Find menu items need a tag to route to the text finder.
        if let find = main.item(at: 1)?.submenu?.items.first(where: { $0.title == "Find…" }) {
            find.tag = Int(NSTextFinder.Action.showFindInterface.rawValue)
        }
        NSApp.mainMenu = main
    }

    // MARK: - View options

    private var appearanceMode: String {
        get { defaults.string(forKey: Key.appearance) ?? "system" }
        set { defaults.set(newValue, forKey: Key.appearance); applyAppearance() }
    }
    private var isFloating: Bool {
        get { defaults.bool(forKey: Key.floating) }
        set { defaults.set(newValue, forKey: Key.floating); applyFloating() }
    }
    private var isTranslucent: Bool {
        get { defaults.bool(forKey: Key.translucent) }
        set { defaults.set(newValue, forKey: Key.translucent); applyTranslucent() }
    }

    private static let defaultFontSize: CGFloat = 13
    private var fontSize: CGFloat {
        get {
            let v = defaults.double(forKey: Key.fontSize)
            return v == 0 ? Self.defaultFontSize : CGFloat(v)
        }
        set {
            defaults.set(Double(min(max(newValue, 8), 72)), forKey: Key.fontSize)
            applyFontSize()
        }
    }
    private func applyFontSize() {
        textView.font = .monospacedSystemFont(ofSize: fontSize, weight: .regular)
    }
    @objc private func fontBigger() { fontSize += 1 }
    @objc private func fontSmaller() { fontSize -= 1 }
    @objc private func fontReset() { fontSize = Self.defaultFontSize }

    private func applyAppearance() {
        switch appearanceMode {
        case "dark":  NSApp.appearance = NSAppearance(named: .darkAqua)
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        default:      NSApp.appearance = nil
        }
    }
    private func applyFloating() {
        window.level = isFloating ? .floating : .normal
        window.collectionBehavior = isFloating ? [.canJoinAllSpaces, .fullScreenAuxiliary] : []
    }
    private func applyTranslucent() {
        window.alphaValue = isTranslucent ? 0.7 : 1.0
    }

    @objc private func setSystem() { appearanceMode = "system" }
    @objc private func setDark() { appearanceMode = "dark" }
    @objc private func setLight() { appearanceMode = "light" }
    @objc private func toggleFloating() { isFloating.toggle() }
    @objc private func toggleTranslucent() { isTranslucent.toggle() }
    @objc private func showAbout() {
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(setSystem): item.state = appearanceMode == "system" ? .on : .off
        case #selector(setDark):   item.state = appearanceMode == "dark" ? .on : .off
        case #selector(setLight):  item.state = appearanceMode == "light" ? .on : .off
        case #selector(toggleFloating):    item.state = isFloating ? .on : .off
        case #selector(toggleTranslucent): item.state = isTranslucent ? .on : .off
        default: break
        }
        return true
    }

    @objc private func clearAll() {
        guard textView.shouldChangeText(in: NSRange(location: 0, length: textView.string.utf16.count), replacementString: "") else { return }
        textView.string = ""
        textView.didChangeText()
    }
}
