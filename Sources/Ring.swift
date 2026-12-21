import SwiftUI

@MainActor final class StateModel: ObservableObject {
  @Published var files: [URL] = [] { didSet { actions = Action.menu(files) } }
  @Published var actions = Action.menu([])
  @Published var hover: Int?
  @Published var awake = false
  var run: (Action) -> Void = { _ in }
  var title: String {
    if files.isEmpty { return "RazexHalo" }
    return files.count == 1
      ? files[0].lastPathComponent
      : String(format: NSLocalizedString("Files · %lld", comment: ""), Int64(files.count))
  }
  func label(_ action: Action) -> String {
    action == .awake && awake
      ? NSLocalizedString("Allow sleep", comment: "")
      : NSLocalizedString(action.rawValue, comment: "")
  }
}

struct Ring: View {
  @ObservedObject var model: StateModel
  @Environment(\.accessibilityReduceMotion) var reduce
  var body: some View {
    HaloContainer {
      ZStack {
        VStack(spacing: 5) {
          if let i = model.hover {
            Image(systemName: model.actions[i].icon).font(.system(size: 28, weight: .medium))
              .foregroundStyle(Color.accentColor)
            Text(model.label(model.actions[i])).font(.headline)
          } else if let file = model.files.first {
            Image(nsImage: NSWorkspace.shared.icon(forFile: file.path)).resizable().frame(
              width: 42, height: 42)
            Text(model.title).font(.caption.bold()).lineLimit(1).truncationMode(.middle)
          } else {
            Image(systemName: "circle.hexagongrid.fill").font(.system(size: 33)).foregroundStyle(
              .tint)
            Text("RazexHalo").font(.system(size: 16, weight: .semibold, design: .rounded))
          }
        }
        .padding(10).frame(width: 124, height: 124)
        .haloCircle()
        ForEach(Array(model.actions.enumerated()), id: \.offset) { index, action in
          let angle = Double(index) * .pi / 3
          let active = model.hover == index
          Button {
            model.run(action)
          } label: {
            VStack(spacing: 5) {
              Image(systemName: action.icon).font(.system(size: 23, weight: .medium))
              Text(model.label(action)).font(.system(size: 11, weight: .medium)).lineLimit(1)
                .minimumScaleFactor(0.78)
            }
            .frame(width: 79, height: 79).contentShape(Circle())
            .foregroundStyle(active ? Color.white : Color.primary)
          }
          .buttonStyle(.plain)
          .haloCircle(active)
          .scaleEffect(active && !reduce ? 1.12 : 1)
          .offset(x: sin(angle) * 121, y: -cos(angle) * 121)
        }
      }.frame(width: 360, height: 360)
    }.animation(reduce ? nil : .spring(response: 0.21, dampingFraction: 0.76), value: model.hover)
  }
}

final class DropView: NSView {
  let model: StateModel
  var close: () -> Void = {}
  var dragging = false
  init(_ state: StateModel) {
    model = state
    super.init(frame: NSRect(x: 0, y: 0, width: 360, height: 360))
    let view = NSHostingView(rootView: Ring(model: state))
    view.frame = bounds
    addSubview(view)
    registerForDraggedTypes([.fileURL])
  }
  required init?(coder: NSCoder) { fatalError() }
  override var isFlipped: Bool { true }
  static func files(_ pb: NSPasteboard) -> [URL] {
    pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
      ?? []
  }
  override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
    dragging = true
    model.files = Self.files(sender.draggingPasteboard)
    return draggingUpdated(sender)
  }
  override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
    model.hover = Action.hit(convert(sender.draggingLocation, from: nil))
    return model.hover == nil || model.files.isEmpty ? [] : .copy
  }
  override func draggingExited(_ sender: NSDraggingInfo?) { model.hover = nil }
  override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
    guard let i = Action.hit(convert(sender.draggingLocation, from: nil)), !model.files.isEmpty
    else { return false }
    let action = model.actions[i]
    DispatchQueue.main.async { self.model.run(action) }
    return true
  }
}

struct HaloContainer<Content: View>: View {
  @ViewBuilder let content: () -> Content
  @ViewBuilder var body: some View {
    if #available(macOS 26, *) { GlassEffectContainer(spacing: 5) { content() } } else { content() }
  }
}

extension View {
  @ViewBuilder func haloButton() -> some View {
    if #available(macOS 26, *) { buttonStyle(.glass) } else { buttonStyle(.bordered) }
  }
  @ViewBuilder func haloCircle(_ active: Bool = false) -> some View {
    if #available(macOS 26, *) {
      glassEffect(.regular.tint(active ? Color.accentColor : nil).interactive(), in: .circle)
    } else {
      background(active ? Color.accentColor : .clear, in: Circle())
        .background(.regularMaterial, in: Circle())
        .overlay(Circle().strokeBorder(.white.opacity(0.25)))
        .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
    }
  }
}
