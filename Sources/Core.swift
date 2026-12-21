import AVFoundation
import Foundation
import ImageIO
import PDFKit
import UniformTypeIdentifiers

enum Action: String, CaseIterable {
  case choose = "Files…"
  case color = "Pick color"
  case shot = "Screenshot"
  case awake = "Stay awake"
  case paste = "Paste files"
  case settings = "Settings"
  case jpg = "JPEG"
  case png = "PNG"
  case small = "Compress"
  case resize = "Fit 1600 px"
  case path = "Copy path"
  case zip = "Zip"
  case text = "Copy text"
  case rotate = "Rotate"
  case merge = "Merge"
  case page = "First page"
  case copy = "Duplicate"
  case reveal = "In Finder"
  case sound = "To M4A"
  case movie = "To MP4"
  case hd = "Fit 720p"
  case info = "Get info"
  var icon: String {
    switch self {
    case .choose: "folder"
    case .color: "eyedropper"
    case .shot: "camera.viewfinder"
    case .awake: "cup.and.saucer"
    case .paste: "clipboard"
    case .settings: "gearshape"
    case .jpg: "photo"
    case .png: "square.on.square"
    case .small: "arrow.down.right.and.arrow.up.left"
    case .resize: "arrow.up.left.and.arrow.down.right"
    case .path: "link"
    case .zip: "doc.zipper"
    case .text: "text.alignleft"
    case .rotate: "rotate.right"
    case .merge: "square.stack.3d.up"
    case .page: "doc.richtext"
    case .copy: "plus.square.on.square"
    case .reveal: "magnifyingglass"
    case .sound: "waveform"
    case .movie: "film"
    case .hd: "video"
    case .info: "info.circle"
    }
  }
  static func menu(_ urls: [URL]) -> [Action] {
    if urls.isEmpty { return [.choose, .shot, .color, .settings, .awake, .paste] }
    let types = urls.map {
      (try? $0.resourceValues(forKeys: [.contentTypeKey]).contentType) ?? UTType(
        filenameExtension: $0.pathExtension) ?? .data
    }
    func all(_ t: UTType) -> Bool { types.allSatisfy { $0.conforms(to: t) } }
    if all(.image) { return [.jpg, .png, .resize, .zip, .path, .small] }
    if all(.pdf) { return [urls.count > 1 ? .merge : .rotate, .page, .text, .zip, .path, .copy] }
    if all(.movie) { return [.movie, .sound, .hd, .zip, .path, .info] }
    if all(.audio) { return [.sound, .copy, .info, .zip, .path, .reveal] }
    return [.copy, .info, .reveal, .zip, .path, .choose]
  }
  static func hit(_ p: CGPoint) -> Int? {
    let x = p.x - 180
    let y = p.y - 180
    guard (73...172).contains(hypot(x, y)) else { return nil }
    return (Int((atan2(x, -y) * 3 / .pi).rounded()) + 6) % 6
  }
}

struct Failure: LocalizedError {
  let errorDescription: String?
  init(_ message: String) { errorDescription = message }
}

enum Engine {
  static func render(_ action: Action, _ urls: [URL]) async throws -> [URL] {
    guard !urls.isEmpty else { throw Failure(NSLocalizedString("Select files", comment: "")) }
    var results = [URL]()
    let fm = FileManager.default
    for source in action == .merge ? [urls[0]] : urls {
      let folder = source.deletingLastPathComponent()
      let staging = folder.appendingPathComponent(".razexhalo-" + UUID().uuidString)
      try fm.createDirectory(at: staging, withIntermediateDirectories: false)
      defer { try? fm.removeItem(at: staging) }
      let ext: String
      switch action {
      case .jpg, .small: ext = "jpg"
      case .png, .resize, .page: ext = "png"
      case .merge, .rotate: ext = "pdf"
      case .sound: ext = "m4a"
      case .movie, .hd: ext = "mp4"
      case .zip: ext = "zip"
      case .copy: ext = source.pathExtension
      default: throw Failure(NSLocalizedString("This action is unavailable.", comment: ""))
      }
      let tmp = staging.appendingPathComponent("output").appendingPathExtension(ext)
      switch action {
      case .copy: try fm.copyItem(at: source, to: tmp)
      case .zip:
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        process.arguments = ["-c", "-k", "--keepParent", source.path, tmp.path]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
          throw Failure(NSLocalizedString("Could not create the ZIP archive.", comment: ""))
        }
      case .movie, .hd, .sound:
        let asset = AVURLAsset(url: source)
        let preset =
          action == .sound
          ? AVAssetExportPresetAppleM4A
          : action == .hd ? AVAssetExportPreset1280x720 : AVAssetExportPresetHighestQuality
        guard let session = AVAssetExportSession(asset: asset, presetName: preset) else {
          throw Failure(NSLocalizedString("This format is not supported.", comment: ""))
        }
        let type: AVFileType = action == .sound ? .m4a : .mp4
        if #available(macOS 15, *) {
          try await session.export(to: tmp, as: type)
        } else {
          session.outputURL = tmp
          session.outputFileType = type
          await session.export()
          guard session.status == .completed else {
            throw session.error ?? Failure(NSLocalizedString("Export failed.", comment: ""))
          }
        }
      case .rotate, .merge, .page:
        try pdf(action, action == .merge ? urls : [source], tmp)
      default: try image(action, source, tmp)
      }
      let stem = source.deletingPathExtension().lastPathComponent + " – RazexHalo"
      var index = 1
      while true {
        var out = folder.appendingPathComponent(stem + (index == 1 ? "" : " \(index)"))
        if !ext.isEmpty { out.appendPathExtension(ext) }
        if fm.fileExists(atPath: out.path) {
          index += 1
          continue
        }
        try fm.moveItem(at: tmp, to: out)
        results.append(out)
        break
      }
    }
    return results
  }
  static func image(_ action: Action, _ url: URL, _ out: URL) throws {
    guard let input = CGImageSourceCreateWithURL(url as CFURL, nil),
      let props = CGImageSourceCopyPropertiesAtIndex(input, 0, nil) as? [CFString: Any],
      let w = props[kCGImagePropertyPixelWidth] as? Int,
      let h = props[kCGImagePropertyPixelHeight] as? Int
    else { throw Failure(NSLocalizedString("Could not read the image.", comment: "")) }
    let size = action == .resize ? min(1600, max(w, h)) : max(w, h)
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: size,
    ]
    guard let cg = CGImageSourceCreateThumbnailAtIndex(input, 0, options as CFDictionary) else {
      throw Failure(NSLocalizedString("Could not decode the image.", comment: ""))
    }
    try save(cg, out, action == .small ? 0.62 : 0.92)
  }
  static func save(_ cg: CGImage, _ out: URL, _ quality: Double) throws {
    let type: UTType = out.pathExtension == "png" ? .png : .jpeg
    guard
      let dest = CGImageDestinationCreateWithURL(out as CFURL, type.identifier as CFString, 1, nil)
    else { throw Failure(NSLocalizedString("Could not write the file.", comment: "")) }
    CGImageDestinationAddImage(
      dest, cg, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
    guard CGImageDestinationFinalize(dest) else {
      throw Failure(NSLocalizedString("Could not save the file.", comment: ""))
    }
  }
  static func pdf(_ action: Action, _ urls: [URL], _ out: URL) throws {
    let result = PDFDocument()
    for url in urls {
      guard let doc = PDFDocument(url: url), !doc.isLocked, doc.pageCount > 0 else {
        throw Failure(NSLocalizedString("The PDF is locked or damaged.", comment: ""))
      }
      for i in 0..<doc.pageCount {
        guard let page = doc.page(at: i) else {
          throw Failure(NSLocalizedString("Could not read the page.", comment: ""))
        }
        if action == .page {
          let preview = page.thumbnail(of: CGSize(width: 1200, height: 1600), for: .cropBox)
          guard let cg = preview.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            throw Failure(NSLocalizedString("Export failed.", comment: ""))
          }
          return try save(cg, out, 1)
        }
        if action == .rotate { page.rotation = (page.rotation + 90) % 360 }
        result.insert(page, at: result.pageCount)
      }
    }
    guard result.write(to: out) else {
      throw Failure(NSLocalizedString("Could not save the PDF.", comment: ""))
    }
  }
}
