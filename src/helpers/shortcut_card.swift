import AppKit
import WebKit

let arguments = CommandLine.arguments
guard arguments.count == 2 else {
    FileHandle.standardError.write("usage: shortcut_card <card.html> | close\n".data(using: .utf8)!)
    exit(2)
}
alarm(0) // SketchyBar scripts inherit a 60-second alarm.
let notification = Notification.Name("local.mac-setup.shortcut-card")
let lock = open(NSTemporaryDirectory() + "local.mac-setup.shortcut-card.lock", O_CREAT | O_RDWR, 0o600)
guard lock >= 0 else { perror("shortcut_card lock"); exit(1) }
// A held lock means a card is open: both forms of the command close it.
if flock(lock, LOCK_EX | LOCK_NB) != 0 || arguments[1] == "close" {
    DistributedNotificationCenter.default().postNotificationName(notification, object: nil, userInfo: nil, deliverImmediately: true)
    exit(0)
}

// Borderless panels refuse key status by default, and Esc needs it.
final class CardPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

final class Card: NSObject, NSApplicationDelegate, WKNavigationDelegate {
    let page: URL
    var panel: CardPanel!
    var web: WKWebView!
    var monitors: [Any] = []
    var previous: NSRunningApplication?

    init(page: URL) { self.page = page }

    func applicationDidFinishLaunching(_ note: Notification) {
        panel = CardPanel(contentRect: NSRect(x: 0, y: 0, width: 1, height: 1),
                          styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        let box = NSView()
        box.wantsLayer = true
        box.layer!.backgroundColor = CGColor(srgbRed: 0x1a/255, green: 0x14/255, blue: 0x16/255, alpha: 1)
        box.layer!.borderColor = CGColor(srgbRed: 0x33/255, green: 0x25/255, blue: 0x2a/255, alpha: 1)
        box.layer!.borderWidth = 1
        box.layer!.cornerRadius = 9
        box.layer!.masksToBounds = true
        panel.contentView = box
        web = WKWebView(frame: box.bounds)
        web.autoresizingMask = [.width, .height]
        web.setValue(false, forKey: "drawsBackground")
        web.navigationDelegate = self
        box.addSubview(web)
        web.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())

        DistributedNotificationCenter.default().addObserver(forName: notification, object: nil, queue: .main) { _ in self.close(restore: true) }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            if app?.processIdentifier != getpid() { self.close(restore: false) }
        }
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        if let m = NSEvent.addGlobalMonitorForEvents(matching: clicks, handler: { _ in self.close(restore: false) }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: clicks, handler: { _ in self.close(restore: true); return nil }) { monitors.append(m) }
        // WKWebView is first responder and would swallow Esc before the panel sees it.
        if let m = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { event in
            if event.keyCode == 53 { self.close(restore: true); return nil }
            return event
        }) { monitors.append(m) }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // A 1pt viewport makes the scroll size equal the page's own content size.
        webView.evaluateJavaScript("[document.documentElement.scrollWidth, document.documentElement.scrollHeight]") { result, _ in
            guard let size = result as? [Double], size.count == 2 else { self.close(restore: false); return }
            let mouse = NSEvent.mouseLocation
            let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main!
            let width = CGFloat(size[0]), height = CGFloat(size[1])
            // Top right, 7pt below the 38pt bar and 8pt from the right edge.
            let frame = NSRect(x: screen.frame.maxX - 8 - width, y: screen.frame.maxY - 38 - 7 - height,
                               width: width, height: height)
            self.panel.setFrame(frame, display: true)
            // A non-bundled process only gets keys (for Esc) once active; the previous app gets focus back on close.
            self.previous = NSWorkspace.shared.frontmostApplication
            NSApp.activate(ignoringOtherApps: true)
            self.panel.makeKeyAndOrderFront(nil)
        }
    }

    // A click elsewhere or an app switch already moves focus, so only the other closes hand it back.
    func close(restore: Bool) {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        panel.orderOut(nil)
        if restore { previous?.activate() }
        NSApp.terminate(nil)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let card = Card(page: URL(fileURLWithPath: arguments[1]).standardizedFileURL)
app.delegate = card
app.run()
