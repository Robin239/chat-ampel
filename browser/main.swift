// Schwebendes Browserfenster: frei verschiebbar, beliebig groß, optional immer im Vordergrund.
import Cocoa
import WebKit

final class App: NSObject, NSApplicationDelegate, WKNavigationDelegate, WKUIDelegate, NSTextFieldDelegate {
    var win: NSWindow!
    let web = WKWebView(frame: .zero, configuration: {
        let c = WKWebViewConfiguration()
        c.websiteDataStore = .default()  // Anmeldungen bleiben gespeichert
        return c
    }())
    let feld = NSTextField()
    let pin = NSButton(title: "Vorne halten", target: nil, action: nil)

    func applicationDidFinishLaunching(_ n: Notification) {
        NSApp.setActivationPolicy(.regular)
        menue()
        win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: 720),
                       styleMask: [.titled, .closable, .miniaturizable, .resizable],
                       backing: .buffered, defer: false)
        win.title = "Browser"
        win.minSize = NSSize(width: 320, height: 240)
        win.center()
        win.setFrameAutosaveName("ChatAmpelBrowser")  // Größe und Platz merken
        win.level = .floating

        func knopf(_ t: String, _ s: Selector, _ tip: String) -> NSButton {
            let b = NSButton(title: t, target: self, action: s); b.bezelStyle = .texturedRounded; b.toolTip = tip; return b
        }
        feld.placeholderString = "Adresse oder Suchbegriff"
        feld.delegate = self
        feld.target = self; feld.action = #selector(laden)
        pin.setButtonType(.switch); pin.state = .on; pin.target = self; pin.action = #selector(vorne)
        let leiste = NSStackView(views: [knopf("‹", #selector(zurueck), "Zurück"), knopf("›", #selector(vor), "Vor"),
                                         knopf("↻", #selector(neu), "Neu laden"), feld, pin])
        leiste.spacing = 6; leiste.edgeInsets = NSEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
        feld.setContentHuggingPriority(.defaultLow, for: .horizontal)

        web.navigationDelegate = self; web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        web.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"
        let alles = NSStackView(views: [leiste, web]); alles.orientation = .vertical; alles.spacing = 0
        alles.setHuggingPriority(.defaultLow, for: .vertical)
        win.contentView = alles
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        let arg = CommandLine.arguments.dropFirst().first(where: { !$0.hasPrefix("-") }) ?? "https://www.google.de"
        oeffnen(arg)
    }

    func oeffnen(_ s: String) {
        var t = s.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { return }
        if !t.contains("://") {
            t = t.contains(".") && !t.contains(" ") ? "https://" + t
                : "https://www.google.de/search?q=" + (t.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? t)
        }
        if let u = URL(string: t) { web.load(URLRequest(url: u)) }
    }

    @objc func laden() { oeffnen(feld.stringValue); win.makeFirstResponder(web) }
    @objc func zurueck() { web.goBack() }
    @objc func vor() { web.goForward() }
    @objc func neu() { web.reload() }
    @objc func vorne() { win.level = pin.state == .on ? .floating : .normal }
    @objc func adresse() { win.makeFirstResponder(feld) }

    func webView(_ w: WKWebView, didCommit n: WKNavigation!) { feld.stringValue = w.url?.absoluteString ?? "" }
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
        win.title = w.title?.isEmpty == false ? w.title! : "Browser"
        if let ziel = ProcessInfo.processInfo.environment["BROWSER_BELEG"] { beleg(ziel) }
    }
    // Prüfbeleg ohne Bildschirmaufnahme-Recht: Leiste + Seite als PNG speichern, dann beenden
    func beleg(_ ziel: String) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            self.web.takeSnapshot(with: nil) { bild, _ in
                guard let bild = bild, let inhalt = self.win.contentView else { return }
                let leiste = inhalt.subviews[0] as! NSStackView
                let rep = leiste.bitmapImageRepForCachingDisplay(in: leiste.bounds)!
                leiste.cacheDisplay(in: leiste.bounds, to: rep)
                let g = NSSize(width: inhalt.bounds.width, height: inhalt.bounds.height)
                let ges = NSImage(size: g); ges.lockFocus()
                NSColor.windowBackgroundColor.setFill(); NSRect(origin: .zero, size: g).fill()
                bild.draw(in: NSRect(x: 0, y: 0, width: g.width, height: g.height - leiste.bounds.height))
                rep.draw(in: NSRect(x: 0, y: g.height - leiste.bounds.height, width: leiste.bounds.width, height: leiste.bounds.height))
                ges.unlockFocus()
                let png = NSBitmapImageRep(data: ges.tiffRepresentation!)!.representation(using: .png, properties: [:])!
                try? png.write(to: URL(fileURLWithPath: ziel)); NSApp.terminate(nil)
            }
        }
    }
    // Links mit target=_blank im selben Fenster öffnen
    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures f: WKWindowFeatures) -> WKWebView? {
        if a.targetFrame == nil { w.load(a.request) }
        return nil
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }

    func menue() {
        let haupt = NSMenu()
        func eintrag(_ titel: String, _ items: [NSMenuItem]) {
            let m = NSMenu(title: titel); items.forEach(m.addItem)
            let i = NSMenuItem(); i.submenu = m; haupt.addItem(i)
        }
        eintrag("Browser", [NSMenuItem(title: "Browser beenden", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")])
        eintrag("Bearbeiten", [
            NSMenuItem(title: "Widerrufen", action: Selector(("undo:")), keyEquivalent: "z"),
            NSMenuItem(title: "Ausschneiden", action: #selector(NSText.cut(_:)), keyEquivalent: "x"),
            NSMenuItem(title: "Kopieren", action: #selector(NSText.copy(_:)), keyEquivalent: "c"),
            NSMenuItem(title: "Einsetzen", action: #selector(NSText.paste(_:)), keyEquivalent: "v"),
            NSMenuItem(title: "Alles auswählen", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"),
        ])
        let l = NSMenuItem(title: "Adresse", action: #selector(adresse), keyEquivalent: "l"); l.target = self
        let r = NSMenuItem(title: "Neu laden", action: #selector(neu), keyEquivalent: "r"); r.target = self
        let w = NSMenuItem(title: "Fenster schließen", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        eintrag("Ansicht", [l, r, w])
        NSApp.mainMenu = haupt
    }
}

let app = NSApplication.shared
let d = App()
app.delegate = d
app.run()
