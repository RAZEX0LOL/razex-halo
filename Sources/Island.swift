import SwiftUI

struct IslandOutline: Shape {
  func path(in r: CGRect) -> Path {
    var p = Path()
    let w = r.width
    let h = r.height
    let a = min(10, h / 4)
    let b = min(25, h / 2)
    p.move(to: .zero)
    p.addQuadCurve(to: CGPoint(x: a, y: a), control: .init(x: a, y: 0))
    p.addLine(to: .init(x: a, y: h - b))
    p.addQuadCurve(to: .init(x: a + b, y: h), control: .init(x: a, y: h))
    p.addLine(to: .init(x: w - a - b, y: h))
    p.addQuadCurve(to: .init(x: w - a, y: h - b), control: .init(x: w - a, y: h))
    p.addLine(to: .init(x: w - a, y: a))
    p.addQuadCurve(to: .init(x: w, y: 0), control: .init(x: w - a, y: 0))
    p.closeSubpath()
    return p
  }
}

@MainActor final class IslandState: ObservableObject {
  let music = Playback()
  @Published var tab: IslandTab = .tools
  @Published var shelf: [URL] = []
  func keep(_ urls: [URL]) {
    var seen = Set(shelf)
    shelf.append(contentsOf: urls.filter { seen.insert($0).inserted })
  }
  @Published var hasNotch = true
  @Published var open = false
  @Published var targeting = false
  @Published var busy = false
  @Published var result = false
  @Published var files: [URL] = [] { didSet { actions = Action.menu(files) } }
  @Published var actions = Action.menu([])
  @Published var width: CGFloat = 200
  @Published var top: CGFloat = 38
  @Published var hover: Action?
  var perform: (Action, [URL]) -> Void = { _, _ in }
  var dismiss: () -> Void = {}
  var title: String {
    if busy { return NSLocalizedString("Processing…", comment: "") }
    if targeting { return NSLocalizedString("Drop files here", comment: "") }
    if files.isEmpty { return NSLocalizedString("Quick actions", comment: "") }
    let name =
      files.count == 1
      ? files[0].lastPathComponent
      : String(format: NSLocalizedString("Files · %lld", comment: ""), Int64(files.count))
    return result ? NSLocalizedString("Saved · ", comment: "") + name : name
  }
  func load(_ urls: [URL], result: Bool = false) {
    tab = .tools
    self.result = result
    targeting = false
    files = urls
    hover = nil
  }
}

struct IslandMotion: AnimatableModifier {
  var progress: CGFloat
  var compactWidth: CGFloat
  let top: CGFloat
  let cameraWidth: CGFloat
  let busy: Bool
  var musicPlaying = false
  var cover: NSImage? = nil
  var extraHeight: CGFloat = 0
  var floating = false

  nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
    get { .init(progress, compactWidth) }
    set {
      progress = newValue.first
      compactWidth = newValue.second
    }
  }

  var reveal: CGFloat {
    let t = min(1, max(0, (progress - 0.78) / 0.22))
    return t * t * (3 - 2 * t)
  }

  func body(content: Content) -> some View {
    let p = min(1.025, max(0, progress))
    let width = compactWidth + (520 - compactWidth) * p
    let height = top + (130 + extraHeight) * p
    content
      .opacity(reveal)
      .offset(y: -5 * (1 - reveal))
      .frame(width: width, height: height, alignment: .top)
      .overlay(alignment: .top) {
        if busy || musicPlaying {
          HStack {
            if busy {
              ProgressView().controlSize(.small)
            } else {
              Cover(image: cover, size: min(26, top - 6))
            }
            Spacer()
            if busy {
              Image(systemName: "waveform").foregroundStyle(.mint)
            } else if p < 0.26 {
              Pulse()
            }
          }
          .frame(width: cameraWidth + 54, height: top)
          .opacity(min(1, max(0, (width - cameraWidth - 80) / 18)) * max(0, 1 - 4 * p))
          .transition(.identity)
        }
      }
      .background(.black)
      .clipShape(
        floating
          ? AnyShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
          : AnyShape(IslandOutline())
      )
      .shadow(color: .black.opacity(0.30 * min(p, 1)), radius: 9, y: 5)
  }
}

struct IslandContent: View {
  @ObservedObject var state: IslandState
  @ObservedObject var model: StateModel
  @ObservedObject var music: Playback
  @Namespace private var selection
  @AppStorage("media") var media = true
  @Environment(\.accessibilityReduceMotion) var reduce
  var body: some View {
    let expanded = state.open
    let playing = media && music.track?.playing == true
    let wide = state.busy || playing
    ZStack(alignment: .top) {
      ZStack(alignment: .top) {
        HStack {
          if state.busy {
            ProgressView().controlSize(.small)
          } else {
            Image(systemName: state.result ? "checkmark.circle.fill" : "circle.hexagongrid.fill")
              .foregroundStyle(state.result ? Color.mint : Color.cyan)
          }
          Text("RazexHalo").font(.headline)
          Spacer()
          Button {
            state.dismiss()
          } label: {
            Image(systemName: "xmark.circle.fill").font(.system(size: 19)).foregroundStyle(
              .secondary)
          }
          .buttonStyle(.plain).accessibilityLabel(NSLocalizedString("Close", comment: ""))
        }.frame(width: 454, height: state.top)
        VStack(spacing: 10) {
          HStack(spacing: 4) {
            ForEach(IslandTab.allCases.filter { $0 != .music || media }, id: \.self) { tab in
              Button {
                state.tab = tab
              } label: {
                HStack(spacing: 6) {
                  Image(systemName: tab.symbol)
                  Text(NSLocalizedString(tab.rawValue, comment: ""))
                  if tab == .shelf && !state.shelf.isEmpty {
                    Text(String(state.shelf.count)).foregroundStyle(.mint)
                  }
                }.font(.system(size: 12, weight: .medium))
                  .frame(maxWidth: .infinity).frame(height: 28)
                  .background {
                    if state.tab == tab {
                      Capsule().fill(.white.opacity(0.16)).matchedGeometryEffect(
                        id: "tab", in: selection)
                    }
                  }
                  .contentShape(Capsule())
              }.buttonStyle(.plain).foregroundStyle(state.tab == tab ? .white : .secondary)
            }
          }.disabled(state.targeting || state.busy)
          Group {
            if state.targeting || state.busy || state.tab == .tools {
              tools
            } else if state.tab == .music {
              PlayerView(music: music)
            } else {
              ShelfView(state: state)
            }
          }.frame(width: 456, height: 104)
            .transition(.opacity)
        }.frame(width: 456).padding(.top, state.top + 4)
          .animation(reduce ? nil : .easeInOut(duration: 0.23), value: state.tab)
          .animation(reduce ? nil : .easeInOut(duration: 0.18), value: state.targeting)
      }
      .frame(width: 456, height: state.top + 168, alignment: .top)
      .allowsHitTesting(expanded)
      .accessibilityHidden(!expanded)
      .modifier(
        IslandMotion(
          progress: expanded ? 1 : 0, compactWidth: state.width + (wide ? 98 : 20), top: state.top,
          cameraWidth: state.width, busy: state.busy, musicPlaying: playing, cover: music.cover,
          extraHeight: 38, floating: !state.hasNotch)
      )
      .animation(reduce ? nil : .easeInOut(duration: 0.26), value: wide)
      .animation(
        reduce ? nil : .spring(response: expanded ? 0.36 : 0.28, dampingFraction: 0.92),
        value: expanded)
    }.frame(width: 540, height: state.top + 188, alignment: .top)
      .opacity(state.hasNotch || expanded ? 1 : 0)
      .animation(reduce ? nil : .easeInOut(duration: 0.18), value: expanded)
      .environment(\.colorScheme, .dark)
  }
  var tools: some View {
    VStack(spacing: 12) {
      HStack(spacing: 8) {
        if let url = state.files.first, !state.targeting {
          Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(
            width: 22, height: 22)
        }
        Text(state.title).lineLimit(1).truncationMode(.middle).font(
          .system(size: 14, weight: .semibold))
        Spacer()
        if !state.files.isEmpty && !state.busy {
          Button(NSLocalizedString("Add to shelf", comment: "")) {
            state.keep(state.files)
            state.tab = .shelf
          }.buttonStyle(.plain).foregroundStyle(.mint)
          Button(NSLocalizedString("Reset", comment: "")) { state.load([]) }.buttonStyle(.plain)
            .foregroundStyle(.secondary)
        }
      }.frame(height: 24)
      if state.targeting || state.busy {
        Label(
          state.busy
            ? NSLocalizedString("Saving a copy beside the original", comment: "")
            : NSLocalizedString("Then choose an action", comment: ""),
          systemImage: state.busy ? "hourglass" : "arrow.down.to.line"
        )
        .foregroundStyle(.mint).frame(maxWidth: .infinity).frame(height: 68)
        .background(.mint.opacity(0.13), in: RoundedRectangle(cornerRadius: 16))
      } else if state.result {
        HStack {
          ScrollView(.horizontal, showsIndicators: false) {
            HStack {
              ForEach(state.files, id: \.self) { url in
                HStack {
                  Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(
                    width: 34, height: 34)
                  Text(NSLocalizedString("Drag file", comment: "")).font(.callout)
                }.padding(9).background(
                  .white.opacity(0.12), in: RoundedRectangle(cornerRadius: 14)
                )
                .onDrag { NSItemProvider(object: url as NSURL) }.help(url.lastPathComponent)
              }
            }
          }
          Button(NSLocalizedString("In Finder", comment: "")) {
            state.perform(.reveal, state.files)
          }.haloButton()
          Button(NSLocalizedString("More", comment: "")) { state.result = false }.haloButton()
        }.frame(height: 68)
      } else {
        HStack(spacing: 6) {
          ForEach(state.actions, id: \.self) { action in
            let selected = state.hover == action
            Button {
              state.perform(action, state.files)
            } label: {
              VStack(spacing: 7) {
                Image(systemName: action.icon).font(.system(size: 20, weight: .medium))
                Text(model.label(action)).font(.system(size: 11, weight: .medium)).lineLimit(1)
                  .minimumScaleFactor(0.76)
              }.frame(width: 71, height: 68)
                .background(
                  selected ? Color.cyan.opacity(0.25) : .white.opacity(0.105),
                  in: RoundedRectangle(cornerRadius: 16)
                )
                .foregroundStyle(selected ? .cyan : .white)
                .scaleEffect(selected && !reduce ? 1.035 : 1)
                .animation(reduce ? nil : .easeInOut(duration: 0.15), value: selected)
            }.buttonStyle(.plain).onHover { inside in
              if inside {
                state.hover = action
              } else if state.hover == action {
                state.hover = nil
              }
            }
          }
        }
      }
    }
  }
}

@MainActor final class IslandHost: NSView {
  let state: IslandState
  var receive: ([URL]) -> Void = { _ in }
  init(_ state: IslandState, model: StateModel) {
    self.state = state
    super.init(frame: .init(x: 0, y: 0, width: 540, height: 195))
    let content = NSHostingView(
      rootView: IslandContent(state: state, model: model, music: state.music))
    content.frame = bounds
    content.autoresizingMask = [.width, .height]
    addSubview(content)
    registerForDraggedTypes([.fileURL])
  }
  required init?(coder: NSCoder) { fatalError() }
  override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
    guard !state.busy,
      sender.draggingSource as? NSView == nil
        || (sender.draggingSource as? NSView)?.window !== window,
      !DropView.files(sender.draggingPasteboard).isEmpty
    else { return [] }
    state.targeting = true
    return .copy
  }
  override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
    state.targeting && !state.busy ? .copy : []
  }
  override func draggingExited(_ sender: NSDraggingInfo?) { state.targeting = false }
  override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
    let files = DropView.files(sender.draggingPasteboard)
    guard state.targeting, !files.isEmpty, !state.busy else { return false }
    receive(files)
    return true
  }
}

final class CameraPanel: NSPanel {
  override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
    frameRect
  }
}
struct PanelPlacement {
  let trigger: CGRect
  let anchor: CGFloat
  let attached: Bool

  init(
    frame: CGRect, visibleTop: CGFloat, inset: CGFloat, gap: CGRect?, displayName: String,
    mode: String
  ) {
    // NSScreen describes obscured regions but doesn't identify the type of camera cutout.
    let floating =
      mode == "island"
      || (mode == "auto"
        && (displayName.localizedCaseInsensitiveContains("PROLED")
          || (inset > 0 && (gap?.width ?? 0) < inset * 4)))
    if !floating, inset > 0, let gap, gap.width > 0 {
      attached = true
      anchor = frame.maxY
      trigger = gap
    } else {
      attached = false
      anchor = min(visibleTop, frame.maxY - inset) - (floating ? 8 : 0)
      trigger = CGRect(
        x: frame.midX - 80, y: anchor - 10, width: 160,
        height: floating ? 10 : frame.maxY - anchor + 10)
    }
  }
}

@MainActor final class Island {
  let state = IslandState()
  let panel = CameraPanel(
    contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
    defer: false)
  let host: IslandHost
  var trigger = CGRect.zero
  var insideSince: Date?
  var until = Date.distantPast
  var blocked = false
  var enabled = false
  var mode = "auto"
  init(model: StateModel) {
    host = IslandHost(state, model: model)
    panel.contentView = host
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = false
    panel.level = .init(rawValue: NSWindow.Level.mainMenu.rawValue + 2)
    panel.collectionBehavior = [
      .canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle,
    ]
    panel.animationBehavior = .none
    panel.ignoresMouseEvents = true
    host.receive = { [weak self] urls in
      guard let self else { return }
      let shelving = self.state.tab == .shelf
      self.state.keep(urls)
      self.present(urls)
      if shelving { self.state.tab = .shelf }
    }
    state.music.onStart = { [weak self] in
      guard let self, !self.state.open, !self.state.busy else { return }
      self.state.tab = .music
    }
    state.dismiss = { [weak self] in self?.collapse() }
    layout()
  }
  func layout() {
    enabled = UserDefaults.standard.bool(forKey: "island")
    guard enabled,
      let screen = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 })
        ?? NSScreen.screens.first
    else {
      collapse()
      trigger = .zero
      panel.orderOut(nil)
      return
    }
    mode = UserDefaults.standard.string(forKey: "placement") ?? "auto"
    let inset = screen.safeAreaInsets.top
    var gap: CGRect?
    if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
      gap = CGRect(
        x: left.maxX, y: screen.frame.maxY - inset, width: right.minX - left.maxX, height: inset)
    }
    let position = PanelPlacement(
      frame: screen.frame, visibleTop: screen.visibleFrame.maxY, inset: inset, gap: gap,
      displayName: screen.localizedName, mode: mode)
    trigger = position.trigger
    state.hasNotch = position.attached
    state.width = trigger.width
    state.top = position.attached ? inset : 36
    let anchor = position.anchor
    let height = state.top + 188
    panel.setFrame(
      .init(x: trigger.midX - 270, y: anchor - height, width: 540, height: height),
      display: true)
    panel.orderFrontRegardless()
  }
  func present(_ files: [URL], result: Bool = false) {
    guard !trigger.isEmpty else { return }
    state.load(files, result: result)
    expand(seconds: result ? 5 : 3)
  }
  func expand(seconds: Double) {
    guard !trigger.isEmpty else { return }
    until = Date().addingTimeInterval(seconds)
    if !state.open && !state.targeting && state.music.track?.playing == true && state.tab == .tools
      && state.files.isEmpty
    {
      state.tab = .music
    }
    state.open = true
    panel.ignoresMouseEvents = false
    panel.orderFrontRegardless()
  }
  func collapse() {
    blocked = true
    insideSince = nil
    state.open = false
    state.hover = nil
    state.targeting = false
    panel.ignoresMouseEvents = true
  }
  func tick(_ down: Bool, mouse: CGPoint = NSEvent.mouseLocation, now: Date = Date()) {
    if enabled != UserDefaults.standard.bool(forKey: "island")
      || (enabled && mode != (UserDefaults.standard.string(forKey: "placement") ?? "auto"))
    {
      layout()
    }
    guard !trigger.isEmpty else { return }
    let wide = state.busy || state.music.track?.playing == true
    let near = trigger.insetBy(dx: wide ? -40 : -5, dy: -4).contains(mouse)
    if !near {
      blocked = false
      insideSince = nil
    }
    if state.open {
      if panel.frame.contains(mouse) || near {
        until = Date().addingTimeInterval(0.35)
      } else if now > until && !down {
        collapse()
        blocked = false
      }
    } else if near && !blocked {
      if down && !state.hasNotch && NSPasteboard(name: .drag).types?.contains(.fileURL) != true {
        return
      }
      let start = insideSince ?? now
      insideSince = start
      if down || now.timeIntervalSince(start) >= 0.16 { expand(seconds: 0.45) }
    }
  }
}
