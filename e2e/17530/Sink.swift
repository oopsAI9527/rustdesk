// Issue 17530 e2e: a full-screen text view on the macOS host. It selects Zhuyin, logs every key
// event it gets with the Caps Lock flag (on the event and in the session state), and writes the
// text it holds to /tmp/e2e17530/sink-text.txt twice a second.
import Carbon
import Cocoa

let dir = "/tmp/e2e17530"

func stamp() -> String {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return f.string(from: Date())
}

func log(_ s: String) {
    let line = "\(stamp()) \(s)\n"
    let path = "\(dir)/sink.log"
    if let h = FileHandle(forWritingAtPath: path) {
        h.seekToEndOfFile()
        h.write(line.data(using: .utf8)!)
        h.closeFile()
    } else {
        try? line.write(toFile: path, atomically: false, encoding: .utf8)
    }
}

func sourceID(_ s: TISInputSource) -> String {
    guard let p = TISGetInputSourceProperty(s, kTISPropertyInputSourceID) else { return "?" }
    return Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String
}

func currentSource() -> String {
    sourceID(TISCopyCurrentKeyboardInputSource().takeRetainedValue())
}

func sources(all: Bool) -> [TISInputSource] {
    (TISCreateInputSourceList(nil, all).takeRetainedValue() as NSArray) as! [TISInputSource]
}

let zhuyin = "com.apple.inputmethod.TCIM.Zhuyin"

func selectZhuyin() {
    let installed = sources(all: true)
    for s in installed where sourceID(s).hasPrefix("com.apple.inputmethod.TCIM") {
        log("installed \(sourceID(s))")
    }
    for want in ["com.apple.inputmethod.TCIM", zhuyin] {
        if let s = installed.first(where: { sourceID($0) == want }) {
            log("enable \(want): \(TISEnableInputSource(s))")
        }
    }
    if let s = sources(all: false).first(where: { sourceID($0) == zhuyin }) {
        log("select \(zhuyin): \(TISSelectInputSource(s))")
    } else {
        log("\(zhuyin) is not enabled")
    }
    log("current input source \(currentSource())")
}

final class SinkTextView: NSTextView {
    // A click from the controller must not move the insertion point into earlier lines.
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        setSelectedRange(NSRange(location: (string as NSString).length, length: 0))
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    var textView: SinkTextView!
    var lastText = ""
    var lastSource = ""
    var lastActive = false
    var lastCaps: Bool? = nil

    func applicationDidFinishLaunching(_ notification: Notification) {
        let frame = NSScreen.main?.frame ?? NSRect(x: 0, y: 0, width: 1024, height: 768)
        window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.title = "Issue 17530 sink"
        let scroll = NSScrollView(frame: window.contentView!.bounds)
        scroll.autoresizingMask = [.width, .height]
        textView = SinkTextView(frame: scroll.bounds)
        textView.autoresizingMask = [.width]
        textView.isRichText = false
        textView.font = NSFont.systemFont(ofSize: 40)
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isAutomaticTextCompletionEnabled = false
        scroll.documentView = textView
        window.contentView = scroll
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(textView)
        NSApp.activate(ignoringOtherApps: true)
        selectZhuyin()

        NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { e in
            let kind = e.type == .keyDown ? "down" : (e.type == .keyUp ? "up" : "flags")
            let evCaps = e.modifierFlags.contains(.capsLock)
            let sysCaps = CGEventSource.flagsState(.combinedSessionState).contains(.maskAlphaShift)
            var chars = ""
            if e.type != .flagsChanged {
                chars = (e.charactersIgnoringModifiers ?? "").unicodeScalars
                    .map { $0.value < 0x20 ? String(format: "\\u%04x", $0.value) : String($0) }
                    .joined()
            }
            log("key \(kind) kc=\(e.keyCode) caps=\(evCaps ? 1 : 0) sys_caps=\(sysCaps ? 1 : 0) chars=\(chars)")
            return e
        }

        Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            let text = self.textView.string
            if text != self.lastText {
                self.lastText = text
                log("text \(text.debugDescription) marked=\(self.textView.hasMarkedText())")
            }
            try? text.write(toFile: "\(dir)/sink-text.txt", atomically: true, encoding: .utf8)
            let source = currentSource()
            if source != self.lastSource {
                self.lastSource = source
                log("input source \(source)")
            }
            let caps = CGEventSource.flagsState(.combinedSessionState).contains(.maskAlphaShift)
            if caps != self.lastCaps {
                self.lastCaps = caps
                log("sys caps \(caps ? 1 : 0)")
            }
            let active = NSApp.isActive && self.window.isKeyWindow
            if active != self.lastActive {
                self.lastActive = active
                log("active \(active)")
            }
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.setActivationPolicy(.regular)
app.delegate = delegate
app.run()
