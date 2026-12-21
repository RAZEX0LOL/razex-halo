import SwiftUI

struct Track: Decodable, Sendable {
  let title: String?
  let artist: String?
  let album: String?
  let artworkData: Data?
  let playing: Bool?
  let durationMicros: Double?
  let elapsedTimeMicros: Double?
  let timestampEpochMicros: Double?
  let playbackRate: Double?
  var duration: Double { (durationMicros ?? 0) / 1e6 }
  func position(_ now: Date) -> Double {
    let delta = timestampEpochMicros.map { max(0, now.timeIntervalSince1970 - $0 / 1e6) } ?? 0
    return min(
      duration,
      max(0, (elapsedTimeMicros ?? 0) / 1e6 + (playing == true ? delta * (playbackRate ?? 1) : 0)))
  }
}
struct MediaEvent: Decodable { let payload: Track }

@MainActor final class Playback: ObservableObject {
  @Published var track: Track?
  @Published var unavailable = false
  var cover: NSImage?
  var stream: Process?
  var onStart: () -> Void = {}
  private func helper(_ args: [String]) -> Process {
    let p = Process()
    let root = Bundle.main.bundleURL.appendingPathComponent("Contents")
    p.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
    p.arguments =
      [
        root.appendingPathComponent("Resources/mediaremote-adapter.pl").path,
        root.appendingPathComponent("Frameworks/MediaRemoteAdapter.framework").path,
      ] + args
    return p
  }
  func accept(_ item: Track) {
    let started = item.playing == true && track?.playing != true
    if item.artworkData != track?.artworkData {
      cover = item.artworkData.flatMap { NSImage(data: $0) }
    }
    track = item.title == nil ? nil : item
    if started && track != nil { onStart() }
  }
  func start() {
    guard stream == nil else { return }
    let p = helper(["stream", "--no-diff", "--micros", "--debounce=80"])
    let pipe = Pipe()
    p.standardOutput = pipe
    do { try p.run() } catch {
      unavailable = true
      return
    }
    stream = p
    unavailable = false
    Task.detached { [weak self] in
      var buffer = Data()
      let reader = pipe.fileHandleForReading
      while true {
        let data = reader.availableData
        if data.isEmpty { break }
        buffer.append(data)
        while let end = buffer.firstIndex(of: 10) {
          let line = buffer.prefix(upTo: end)
          buffer.removeSubrange(...end)
          if let event = try? JSONDecoder().decode(MediaEvent.self, from: line) {
            await self?.receive(event.payload, from: p)
          }
        }
      }
      await self?.ended(p)
    }
  }
  func receive(_ item: Track, from process: Process) { if stream === process { accept(item) } }
  func ended(_ process: Process) {
    if stream === process {
      stream = nil
      unavailable = true
      track = nil
      cover = nil
    }
  }
  func stop() {
    if stream?.isRunning == true { stream?.terminate() }
    stream = nil
    track = nil
    cover = nil
  }
  func send(_ args: [String]) {
    let p = helper(args)
    p.standardOutput = FileHandle.nullDevice
    do { try p.run() } catch { unavailable = true }
  }
}

struct Cover: View {
  let image: NSImage?
  let size: CGFloat
  var body: some View {
    ZStack {
      if let image {
        Image(nsImage: image).resizable().scaledToFill()
      } else {
        LinearGradient(
          colors: [.indigo, .pink], startPoint: .topLeading, endPoint: .bottomTrailing)
        Image(systemName: "music.note").font(.system(size: size * 0.43, weight: .medium))
      }
    }.frame(width: size, height: size).clipShape(RoundedRectangle(cornerRadius: size * 0.2))
  }
}

struct Pulse: View {
  @Environment(\.accessibilityReduceMotion) var reduce
  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 24, paused: reduce)) { context in
      let time = reduce ? 0 : context.date.timeIntervalSinceReferenceDate
      HStack(spacing: 2) {
        ForEach(0..<5, id: \.self) { i in
          let wave = sin(time * (5 + Double(i)) + Double(i) * 1.7)
          Capsule().fill(.mint).frame(width: 2.4, height: 12 + wave * 7)
        }
      }.frame(width: 24, height: 22)
    }
  }
}

struct PlayerView: View {
  @ObservedObject var music: Playback
  private func control(_ code: Int, _ icon: String, _ title: String) -> some View {
    Button {
      music.send(["send", String(code)])
    } label: {
      Image(systemName: icon).font(.system(size: code == 2 ? 23 : 17)).frame(width: 34, height: 38)
    }.buttonStyle(.plain).accessibilityLabel(title).help(title)
  }
  var body: some View {
    if let track = music.track {
      HStack(spacing: 15) {
        Cover(image: music.cover, size: 84)
        VStack(alignment: .leading, spacing: 9) {
          HStack {
            VStack(alignment: .leading, spacing: 4) {
              Text(track.title ?? "").font(.headline)
              Text(track.artist ?? track.album ?? NSLocalizedString("Now playing", comment: ""))
                .foregroundStyle(.secondary)
            }.lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 2) {
              control(5, "backward.fill", NSLocalizedString("Previous", comment: ""))
              control(
                2, track.playing == true ? "pause.fill" : "play.fill",
                track.playing == true
                  ? NSLocalizedString("Pause", comment: "") : NSLocalizedString("Play", comment: "")
              )
              control(4, "forward.fill", NSLocalizedString("Next", comment: ""))
            }
          }
          if track.duration > 0 {
            TimelineView(.periodic(from: .now, by: 1)) { context in
              let value = track.position(context.date)
              HStack {
                Text(clock(value))
                GeometryReader { geo in
                  Capsule().fill(.white.opacity(0.2)).frame(height: 4)
                    .overlay(alignment: .leading) {
                      Capsule().fill(.mint).frame(
                        width: geo.size.width * value / track.duration, height: 4)
                    }
                    .frame(height: 18).contentShape(Rectangle()).onTapGesture { pt in
                      music.send([
                        "seek",
                        String(Int(track.duration * 1e6 * min(1, max(0, pt.x / geo.size.width)))),
                      ])
                    }
                }.frame(height: 18)
                Text(clock(track.duration))
              }.font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
          }
        }
      }
    } else {
      Label(
        music.unavailable
          ? NSLocalizedString("Media controls unavailable", comment: "")
          : NSLocalizedString("Play music in a Mac app to get started", comment: ""),
        systemImage: "music.note.list"
      ).foregroundStyle(.secondary)
      if music.unavailable { Button(NSLocalizedString("Retry", comment: "")) { music.start() } }
    }
  }
  func clock(_ t: Double) -> String { String(format: "%d:%02d", Int(t) / 60, Int(t) % 60) }
}

enum IslandTab: String, CaseIterable {
  case tools = "Actions"
  case music = "Music"
  case shelf = "Shelf"
  var symbol: String {
    switch self {
    case .tools: "square.grid.2x2"
    case .music: "music.note"
    case .shelf: "tray"
    }
  }
}
struct ShelfView: View {
  @ObservedObject var state: IslandState
  var body: some View {
    if state.shelf.isEmpty {
      Label(
        NSLocalizedString("Drag files to the top panel", comment: ""),
        systemImage: "tray.and.arrow.down"
      ).foregroundStyle(
        .secondary)
    } else {
      HStack {
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(spacing: 8) {
            ForEach(state.shelf, id: \.self) { url in
              VStack(spacing: 6) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(
                  width: 38, height: 38)
                Text(url.lastPathComponent).font(.caption).lineLimit(1).truncationMode(.middle)
              }.frame(width: 94, height: 78).background(
                .white.opacity(0.09), in: RoundedRectangle(cornerRadius: 13)
              )
              .onTapGesture { state.load([url]) }
              .onDrag { NSItemProvider(object: url as NSURL) }
              .overlay(alignment: .topTrailing) {
                Button {
                  state.shelf.removeAll { $0 == url }
                } label: {
                  Image(systemName: "xmark.circle.fill").padding(4)
                }
                .buttonStyle(.plain).help(NSLocalizedString("Remove from shelf", comment: ""))
              }.help(url.lastPathComponent)
            }
          }
        }
        VStack(spacing: 10) {
          Button(NSLocalizedString("Select all", comment: "")) { state.load(state.shelf) }
            .haloButton()
          Button(NSLocalizedString("Clear", comment: "")) { state.shelf = [] }.buttonStyle(.plain)
            .foregroundStyle(.secondary)
        }
      }
    }
  }
}
