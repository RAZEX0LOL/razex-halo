import PDFKit
import SwiftUI

@MainActor final class RazexHalo: NSObject, NSApplicationDelegate {
  let model = StateModel()
  lazy var island = Island(model: model)
  lazy var drop = DropView(model)
  let panel = NSPanel(
    contentRect: NSRect(x: 0, y: 0, width: 360, height: 360),
    styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
  let picker = NSColorSampler()
  var awake: Process?
  var preferences: NSWindow?
  var heldSince: Date?
  var used = false
  var lastDrag = NSPasteboard(name: .drag).changeCount
  var fired = false
  var busy = false
  var monitor: Any?
  func applicationDidFinishLaunching(_ notification: Notification) {
    UserDefaults.standard.register(defaults: [
      "media": true, "island": true, "drag": true, "quick": true, "show": true,
    ])
    item.button?.image = NSImage(
      systemSymbolName: "circle.hexagongrid", accessibilityDescription: "RazexHalo")
    island.state.perform = { [weak self] action, files in
      self?.run(action, islandFiles: files)
    }
    NotificationCenter.default.addObserver(
      self, selector: #selector(refreshScreens),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
    item.button?.toolTip = "RazexHalo"
    let menu = NSMenu()
    for (name, selector, key) in [
      (NSLocalizedString("Open RazexHalo", comment: ""), #selector(openRing), "o"),
      (NSLocalizedString("Top panel", comment: ""), #selector(openIsland), "i"),
      (NSLocalizedString("Choose files…", comment: ""), #selector(choose), "f"),
      (NSLocalizedString("Settings…", comment: ""), #selector(settings), ","),
      (NSLocalizedString("Quit RazexHalo", comment: ""), #selector(quit), "q"),
    ] {
      menu.addItem(withTitle: name, action: selector, keyEquivalent: key).target = self
    }
    item.menu = menu
    panel.contentView = drop
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = false
    panel.level = .popUpMenu
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
    panel.animationBehavior = .none
    model.run = { [weak self] in self?.run($0) }
    monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) {
      [weak self] _ in self?.hide()
    }
    NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .keyDown]) { [weak self] event in
      guard let self, self.panel.isVisible else { return event }
      if event.keyCodeIfKeyboard == 53 {
        self.hide()
        return nil
      }
      if event.type == .leftMouseDown {
        guard event.window === self.panel else {
          self.hide()
          return event
        }
        let point = self.drop.convert(event.locationInWindow, from: nil)
        self.model.hover = Action.hit(point)
        if self.model.hover == nil {
          self.hide()
          return nil
        }
      }
      return event
    }
    let timer = Timer(timeInterval: 0.045, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.tick() }
    }
    RunLoop.main.add(timer, forMode: .common)
    if CommandLine.arguments.contains("--island") {
      island.expand(seconds: 20)
      return
    }
    if CommandLine.arguments.contains("--preview")
      || !UserDefaults.standard.bool(forKey: "introduced")
    {
      UserDefaults.standard.set(true, forKey: "introduced")
      openRing()
    }
  }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    openRing()
    return true
  }
  @objc func refreshScreens() { island.layout() }
  @objc func openIsland() {
    if island.trigger.isEmpty {
      settings()
      return
    }
    hide()
    island.expand(seconds: 5)
  }
  func tick() {
    let flags = NSEvent.modifierFlags.intersection([.option, .command, .control, .shift])
    let down = NSEvent.pressedMouseButtons & 1 != 0
    let mediaEnabled = UserDefaults.standard.bool(forKey: "media") && !island.trigger.isEmpty
    let music = island.state.music
    if mediaEnabled && music.stream == nil && !music.unavailable { music.start() }
    if !mediaEnabled {
      if music.stream != nil { music.stop() }
      if island.state.tab == .music { island.state.tab = .tools }
    }
    island.tick(down)
    let drag = NSPasteboard(name: .drag)
    if !down {
      lastDrag = drag.changeCount
      fired = false
    }
    if down && !fired && flags.contains(.option) && UserDefaults.standard.bool(forKey: "drag")
      && drag.changeCount != lastDrag
    {
      let files = DropView.files(drag)
      if !files.isEmpty {
        fired = true
        show(files, true)
      }
    }
    if flags == [.option, .command] && !down && UserDefaults.standard.bool(forKey: "quick") {
      if heldSince == nil { heldSince = Date() }
      if !used && Date().timeIntervalSince(heldSince!) > 0.4 {
        used = true
        openRing()
      }
    } else {
      heldSince = nil
      used = false
    }
    guard panel.isVisible else { return }
    if drop.dragging {
      if !down { hide() }
    } else {
      let point = drop.convert(panel.convertPoint(fromScreen: NSEvent.mouseLocation), from: nil)
      let i = Action.hit(point)
      if model.hover != i { model.hover = i }
    }
  }
  func hide() {
    panel.orderOut(nil)
    drop.dragging = false
    model.hover = nil
  }
  @objc func openRing() { show([], false) }
  func show(_ files: [URL], _ dragging: Bool) {
    guard !busy else { return }
    let mouse = NSEvent.mouseLocation
    guard let frame = NSScreen.screens.first(where: { $0.frame.contains(mouse) })?.visibleFrame
    else { return }
    model.files = files
    model.hover = nil
    drop.dragging = dragging
    panel.setFrameOrigin(
      NSPoint(
        x: max(frame.minX, min(mouse.x - 180, frame.maxX - 360)),
        y: max(frame.minY, min(mouse.y - 180, frame.maxY - 360))))
    panel.orderFrontRegardless()
  }
  @objc func choose() { selectFiles(false) }
  func selectFiles(_ inIsland: Bool) {
    NSApp.activate(ignoringOtherApps: true)
    let dialog = NSOpenPanel()
    dialog.allowsMultipleSelection = true
    dialog.canChooseDirectories = true
    if dialog.runModal() == .OK {
      if inIsland { island.present(dialog.urls) } else { show(dialog.urls, false) }
    }
  }
  @objc func settings() {
    if preferences == nil {
      let window = NSWindow(contentViewController: NSHostingController(rootView: Preferences()))
      window.title = "RazexHalo"
      window.styleMask = [.titled, .closable]
      window.isReleasedWhenClosed = false
      window.center()
      preferences = window
    }
    NSApp.activate(ignoringOtherApps: true)
    preferences?.makeKeyAndOrderFront(nil)
  }
  @objc func quit() { NSApp.terminate(nil) }
  func applicationWillTerminate(_ notification: Notification) {
    island.state.music.stop()
    if awake?.isRunning == true { awake?.terminate() }
  }
  func alert(_ message: String) {
    NSApp.activate(ignoringOtherApps: true)
    let alert = NSAlert()
    alert.messageText = "RazexHalo"
    alert.informativeText = message
    alert.runModal()
  }
  func copy(_ value: String) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(value, forType: .string)
  }
  func run(_ action: Action, islandFiles: [URL]? = nil) {
    guard !busy else { return }
    let inIsland = islandFiles != nil
    let files = islandFiles ?? model.files
    if inIsland { island.collapse() }
    hide()
    do {
      switch action {
      case .choose: selectFiles(inIsland)
      case .settings: settings()
      case .paste:
        let urls = DropView.files(.general)
        if urls.isEmpty {
          alert(NSLocalizedString("Copy files in Finder first.", comment: ""))
        } else if inIsland {
          island.present(urls)
        } else {
          show(urls, false)
        }
      case .color:
        picker.show { [weak self] color in
          guard let c = color?.usingColorSpace(.sRGB) else { return }
          Task { @MainActor in
            self?.copy(
              String(
                format: "#%02X%02X%02X", Int(round(c.redComponent * 255)),
                Int(round(c.greenComponent * 255)), Int(round(c.blueComponent * 255))))
          }
        }
      case .shot:
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        p.arguments = ["-ic"]
        try p.run()
      case .awake:
        if let awake, awake.isRunning {
          awake.terminate()
          self.awake = nil
        } else {
          let p = Process()
          p.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
          p.arguments = ["-i", "-w", String(ProcessInfo.processInfo.processIdentifier)]
          try p.run()
          awake = p
        }
        model.awake = awake != nil
        item.button?.title = model.awake ? "☕" : ""
        item.length = model.awake ? NSStatusItem.variableLength : NSStatusItem.squareLength
      case .path: copy(files.map(\.path).joined(separator: "\n"))
      case .text:
        let value = files.compactMap { PDFDocument(url: $0)?.string }.joined(separator: "\n")
        if value.isEmpty {
          alert(NSLocalizedString("No text could be extracted from this PDF.", comment: ""))
        } else {
          copy(value)
        }
      case .info:
        alert(
          try files.map { url in
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            return url.lastPathComponent + " · "
              + ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
          }.joined(separator: "\n"))
      case .reveal: NSWorkspace.shared.activateFileViewerSelecting(files)
      default:
        busy = true
        island.state.result = false
        island.state.busy = true
        item.button?.image = NSImage(
          systemSymbolName: "hourglass",
          accessibilityDescription: NSLocalizedString("Processing", comment: ""))
        Task {
          defer {
            busy = false
            island.state.busy = false
            item.button?.image = NSImage(
              systemSymbolName: "circle.hexagongrid", accessibilityDescription: "RazexHalo")
          }
          do {
            let output = try await Engine.render(action, files)
            island.present(output, result: true)
            if UserDefaults.standard.bool(forKey: "show") {
              NSWorkspace.shared.activateFileViewerSelecting(output)
            }
          } catch { alert(error.localizedDescription) }
        }
      }
    } catch { alert(error.localizedDescription) }
  }
}
extension NSEvent {
  var keyCodeIfKeyboard: UInt16? { type == .keyDown ? keyCode : nil }
}
struct Preferences: View {
  @AppStorage("media") var media = true
  @AppStorage("placement") var placement = "auto"
  @AppStorage("island") var island = true
  @AppStorage("drag") var drag = true
  @AppStorage("quick") var quick = true
  @AppStorage("show") var show = true
  var body: some View {
    Form {
      Section(NSLocalizedString("Controls", comment: "")) {
        Toggle(NSLocalizedString("Top panel", comment: ""), isOn: $island)
        Picker(NSLocalizedString("Position", comment: ""), selection: $placement) {
          Text(NSLocalizedString("Automatic", comment: "")).tag("auto")
          Text(NSLocalizedString("At the notch", comment: "")).tag("notch")
          Text(NSLocalizedString("Below Dynamic Island", comment: "")).tag("island")
        }.disabled(!island)
        Toggle(NSLocalizedString("Music widget", comment: ""), isOn: $media).disabled(!island)
        Toggle(NSLocalizedString("Press ⌥ while dragging a file", comment: ""), isOn: $drag)
        Toggle(NSLocalizedString("Hold ⌥ ⌘ for quick actions", comment: ""), isOn: $quick)
      }
      Section {
        Toggle(NSLocalizedString("Show results in Finder", comment: ""), isOn: $show)
      } footer: {
        Text(
          NSLocalizedString(
            "RazexHalo saves copies beside the originals. Colors, screenshots, paths and PDF text go to the clipboard.",
            comment: "")
        )
      }
    }.formStyle(.grouped).frame(width: 430, height: 392)
  }
}
let app = NSApplication.shared
let delegate = RazexHalo()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()
