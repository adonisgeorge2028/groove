import AppKit
import SwiftUI
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let state = PlayerState()
    let beat = BeatState()
    let analyzer = AudioAnalyzer()
    lazy var service = NowPlayingService(state: state)
    var island: NSPanel!
    var desktop: NSWindow!
    var glowWindow: NSWindow!
    var statusItem: NSStatusItem!
    var islandVisible = true
    var desktopVisible = true
    var beatOn = false

    func applicationDidFinishLaunching(_ n: Notification) {
        buildIsland()
        buildDesktop()
        buildGlow()
        buildMenu()
        analyzer.onGlow = { [weak self] g in self?.beat.glow = g }
        service.start()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.relayout() }
        }
    }

    func relayout() {
        layoutIsland()
        if let f = NSScreen.main?.frame {
            desktop.setFrame(f, display: true)
            glowWindow.setFrame(f, display: true)
        }
    }

    // MARK: Island (fixed-size, transparent window; only the SwiftUI shape animates, so hover is smooth)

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
    }

    func layoutIsland() {
        guard let screen = NSScreen.main else { return }
        let size = IslandView.expandedSize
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

    // MARK: Beat Glow (edge lights)

    func buildGlow() {
        let screen = NSScreen.main!
        glowWindow = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        glowWindow.level = .statusBar
        glowWindow.backgroundColor = .clear
        glowWindow.isOpaque = false
        glowWindow.hasShadow = false
        glowWindow.ignoresMouseEvents = true
        glowWindow.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        glowWindow.contentView = NSHostingView(rootView: BeatGlowView(beat: beat, state: state))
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
        m.addItem(item("Beat Glow (edge lights)", #selector(toggleBeat), checked: beatOn))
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
    @objc func toggleBeat() {
        beatOn.toggle()
        if beatOn {
            glowWindow.orderFrontRegardless()
            analyzer.start()
        } else {
            analyzer.stop()
            glowWindow.orderOut(nil)
        }
        rebuildMenu()
    }
    @objc func openDiary() { NSWorkspace.shared.open(Diary.url) }
    @objc func toggleRecord() { state.showRecord.toggle(); rebuildMenu() }
    @objc func pickStyle(_ sender: NSMenuItem) {
        if let s = sender.representedObject as? LyricStyle { state.lyricStyle = s }
        rebuildMenu()
    }
}
