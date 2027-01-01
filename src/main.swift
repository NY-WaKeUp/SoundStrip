import AppKit
import OSLog
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let status: NSStatusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let engine: Player = Player()
    private let controls: NSPopover = NSPopover()
    private var restartAfterSleep: Bool = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        controls.behavior = .transient
        controls.delegate = self
        controls.contentViewController = NSHostingController(rootView: Controls(engine: engine))
        status.button?.action = #selector(toggle)
        status.button?.target = self
        status.button?.toolTip = "SoundStrip · 点击调整频谱"
        status.button?.setAccessibilityLabel("SoundStrip 音乐频谱")
        engine.paint = { [weak self] (image: NSImage) in self?.status.button?.image = image }
        let center: NotificationCenter = NSWorkspace.shared.notificationCenter
        center.addObserver(
            self, selector: #selector(sleeping), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(
            self, selector: #selector(waking), name: NSWorkspace.didWakeNotification, object: nil)
        engine.start()
        if engine.error != nil { toggle() }
    }

    @objc private func sleeping() {
        restartAfterSleep = engine.running
        engine.stop()
    }
    @objc private func waking() { if restartAfterSleep { engine.start() } }
    func applicationWillTerminate(_ notification: Notification) { engine.stop() }

    @objc private func toggle() {
        guard let button: NSStatusBarButton = status.button else { return }
        if controls.isShown {
            controls.performClose(nil)
            return
        }
        engine.preview = true
        NSApp.activate(ignoringOtherApps: true)
        controls.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        controls.contentViewController?.view.window?.makeKey()
    }
    func popoverDidClose(_ notification: Notification) { engine.preview = false }
}

let app: NSApplication = NSApplication.shared
let delegate: AppDelegate = AppDelegate()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()
