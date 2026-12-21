import AppKit
import SwiftUI

@main struct IslandSmoke {
  @MainActor static func main() {
    _ = NSApplication.shared
    UserDefaults.standard.register(defaults: ["island": true])
    for step in Array(0...100) + Array((0...100).reversed()) + [0, 55, 80, 68, 95, 100, 33, 0] {
      let motion = IslandMotion(
        progress: CGFloat(step) / 100, compactWidth: 270, top: 45, cameraWidth: 250, busy: false,
        extraHeight: 38)
      precondition((0...1).contains(motion.reveal))
      if step <= 78 { precondition(motion.reveal == 0) }
      if step == 100 { precondition(motion.reveal == 1) }
    }
    for step in [0, 40, 78, 85, 95, 100] {
      let motion = IslandMotion(
        progress: CGFloat(step) / 100, compactWidth: 270, top: 45, cameraWidth: 250, busy: false,
        extraHeight: 38)
      let view = Color.white.frame(width: 456, height: 213).modifier(motion).frame(
        width: 540, height: 233, alignment: .top)
      let renderer = ImageRenderer(content: view)
      let bitmap = NSBitmapImageRep(cgImage: renderer.cgImage!)
      let center = bitmap.colorAt(x: 270, y: 25)!.usingColorSpace(.deviceRGB)!
      precondition(center.alphaComponent > 0.99)
      if step <= 78 { precondition(center.redComponent < 0.01) }
      if step == 100 { precondition(center.redComponent > 0.99) }
      for y in stride(from: 0, to: 233, by: 4) {
        for x in stride(from: 0, to: 540, by: 4) {
          let pixel = bitmap.colorAt(x: x, y: y)!.usingColorSpace(.deviceRGB)!
          if pixel.alphaComponent > 0.1 && pixel.redComponent > 0.1 {
            precondition(step > 78 && CGFloat(y) <= 46 + 1.68 * CGFloat(step))
          }
        }
      }
    }
    print("PASS 210 animation states and 6 rendered frames")
    let display = CGRect(x: -1600, y: 0, width: 1600, height: 1000)
    let cutout = CGRect(x: -900, y: 960, width: 200, height: 40)
    let pro = PanelPlacement(
      frame: display, visibleTop: 960, inset: 40, gap: cutout, displayName: "PROLED XDR",
      mode: "auto")
    let forced = PanelPlacement(
      frame: display, visibleTop: 960, inset: 40, gap: cutout, displayName: "Built-in",
      mode: "island")
    precondition(!pro.attached && pro.anchor < 960 && pro.trigger == forced.trigger)
    let desktop = PanelPlacement(
      frame: display, visibleTop: 976, inset: 0, gap: nil, displayName: "External", mode: "auto")
    precondition(!desktop.attached && desktop.anchor == 976 && desktop.trigger.midX == -800)
    print("PASS simulated PROLED XDR, manual Dynamic Island, desktop")
    let island = Island(model: StateModel())
    guard !island.trigger.isEmpty else {
      print("SKIP no enabled camera housing")
      return
    }
    let rect = island.trigger
    let center = CGPoint(x: rect.midX, y: rect.midY)
    let t = Date()
    precondition(
      island.panel.frame.maxY == (island.state.hasNotch ? rect.maxY : rect.minY + 10)
        && island.panel.frame.midX == rect.midX)
    precondition(island.panel.ignoresMouseEvents)
    print("PASS camera geometry", rect)
    island.tick(false, mouse: center, now: t)
    precondition(!island.state.open)
    island.tick(false, mouse: center, now: t.addingTimeInterval(0.2))
    precondition(island.state.open && !island.panel.ignoresMouseEvents)
    island.tick(false, mouse: .zero, now: t.addingTimeInterval(2))
    precondition(!island.state.open && island.panel.ignoresMouseEvents)
    print("PASS hover delay, expand, collapse, click-through")
    if island.state.hasNotch { island.tick(true, mouse: center) } else { island.expand(seconds: 1) }
    precondition(island.state.open)
    let fixture = URL(fileURLWithPath: "build/fixture.mov")
    island.host.receive([fixture])
    precondition(island.state.actions.contains(.movie) && island.state.files == [fixture])
    island.present([fixture], result: true)
    precondition(island.state.result)
    island.state.load([])
    precondition(!island.state.result && island.state.actions.contains(.settings))
    island.state.tab = .shelf
    let second = URL(fileURLWithPath: "Info.plist")
    island.host.receive([fixture, second, fixture])
    precondition(island.state.shelf == [fixture, second] && island.state.tab == .shelf)
    island.state.load([fixture])
    precondition(island.state.tab == .tools)
    island.state.shelf.removeAll()
    precondition(FileManager.default.fileExists(atPath: second.path))
    print("PASS shelf order, deduplication, selection, clear")
    island.collapse()
    let player = island.state.music
    let raw =
      #"{"payload":{"title":"RazexHalo","artist":"Fixture","durationMicros":90000000,"elapsedTimeMicros":10000000,"timestampEpochMicros":2000000,"playing":true}}"#
    let decoder = JSONDecoder()
    player.accept(try! decoder.decode(MediaEvent.self, from: Data(raw.utf8)).payload)
    precondition(
      island.state.tab == .music && player.track?.position(Date(timeIntervalSince1970: 7)) == 15)
    player.accept(
      try! decoder.decode(
        MediaEvent.self, from: Data(raw.replacingOccurrences(of: "true", with: "false").utf8)
      ).payload)
    precondition(player.track?.position(Date(timeIntervalSince1970: 7)) == 10)
    player.accept(try! decoder.decode(Track.self, from: Data("{}".utf8)))
    precondition(player.track == nil)
    print("PASS media events, progress, pause, idle")
    print("PASS drag activation, file routing, result, reset")
  }
}
