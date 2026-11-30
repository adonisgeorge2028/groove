import AppKit
import SwiftUI
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let state = PlayerState()
    lazy var service = NowPlayingService(state: state)
    var island: NSPanel!
    var desktop: NSWindow!
    var statusItem: NSStatusItem!
    var bag = Set<AnyCancellable>()
    var islandVisible = true
    var desktopVisible = true

    func applicationDidFinishLaunching(_ n: Notification) {
        buildIsland()
        buildDesktop()
        buildMenu()
        service.start()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.layoutIsland(); self?.desktop.setFrame(NSScreen.main!.frame, display: true) }
        }
    }

    // MARK: Island

    func buildIsland() {
        island = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                         backing: .buffered, defer: false)
        island.isFloatingPanel = true
        island.level = .statusBar
        island.backgroundColor = .clear
        island.isOpaque = false
        island.hasShadow = false
        island.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        island.contentView = NSHostingView(rootView: IslandView(state: state, service: service))
        layoutIsland()
        island.orderFrontRegardless()

        state.$expanded.removeDuplicates().sink { [weak self] _ in
            // Let the SwiftUI animation start, then resize the window around it.
            DispatchQueue.main.async { self?.layoutIsland(animated: true) }
        }.store(in: &bag)
    }

    func layoutIsland(animated: Bool = false) {
        guard let screen = NSScreen.main else { return }
        let size = state.expanded ? IslandView.expandedSize : IslandView.compactSize
        let frame = NSRect(x: screen.frame.midX - size.width / 2,
                           y: screen.frame.maxY - size.height,
                           width: size.width, height: size.height)
        island.setFrame(frame, display: true, animate: false)
    }

    // MARK: Desktop overlay

    func buildDesktop() {
        let screen = NSScreen.main!
        desktop = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        desktop.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
        desktop.backgroundColor = .clear
        desktop.isOpaque = false
        desktop.hasShadow = false
        desktop.ignoresMouseEvents = true
        desktop.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        desktop.contentView = NSHostingView(rootView: DesktopView(state: state))
        desktop.orderFrontRegardless()
    }

    // MARK: Menu bar

    func buildMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "record.circle", accessibilityDescription: "Groove")
        rebuildMenu()
    }

    func rebuildMenu() {
        let m = NSMenu()
        m.addItem(item("Island", #selector(toggleIsland), checked: islandVisible))
        m.addItem(item("Desktop lyrics", #selector(toggleDesktop), checked: desktopVisible))
        m.addItem(item("Spinning record", #selector(toggleRecord), checked: state.showRecord))
        m.addItem(.separator())
        for s in LyricStyle.allCases {
            let it = item(s.rawValue, #selector(pickStyle(_:)), checked: state.lyricStyle == s)
            it.representedObject = s
            m.addItem(it)
        }
        m.addItem(.separator())
        m.addItem(item("Open listening diary", #selector(openDiary), checked: false))
        m.addItem(NSMenuItem(title: "Quit Groove", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = m
    }

    func item(_ title: String, _ sel: Selector, checked: Bool) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: sel, keyEquivalent: "")
        i.target = self
        i.state = checked ? .on : .off
        return i
    }

    @objc func toggleIsland() {
        islandVisible.toggle()
        islandVisible ? island.orderFrontRegardless() : island.orderOut(nil)
        rebuildMenu()
    }
    @objc func toggleDesktop() {
        desktopVisible.toggle()
        desktopVisible ? desktop.orderFrontRegardless() : desktop.orderOut(nil)
        rebuildMenu()
    }
    @objc func openDiary() { NSWorkspace.shared.open(Diary.url) }
    @objc func toggleRecord() { state.showRecord.toggle(); rebuildMenu() }
    @objc func pickStyle(_ sender: NSMenuItem) {
        if let s = sender.representedObject as? LyricStyle { state.lyricStyle = s }
        rebuildMenu()
    }
}
