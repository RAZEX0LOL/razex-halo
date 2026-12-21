import AVFoundation
import Foundation
import PDFKit

@main struct Smoke {
  static func main() async throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: dir) }
    let file = dir.appendingPathComponent("source.png")
    let ctx = CGContext(
      data: nil, width: 2000, height: 1000, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setFillColor(red: 0.2, green: 0.5, blue: 0.9, alpha: 1)
    ctx.fill(CGRect(x: 0, y: 0, width: 2000, height: 1000))
    try Engine.save(ctx.makeImage()!, file, 1)
    let original = try Data(contentsOf: file)
    for i in 0..<6 {
      let a = Double(i) * .pi / 3
      precondition(Action.hit(CGPoint(x: 180 + 121 * sin(a), y: 180 - 121 * cos(a))) == i)
    }
    precondition(Action.hit(CGPoint(x: 180, y: 180)) == nil)
    precondition(Action.menu([file]).contains(.jpg))
    print("PASS ring geometry and file detection")
    for action: Action in [.jpg, .png, .resize, .small, .copy, .zip, .jpg] {
      let out = try await Engine.render(action, [file])[0]
      let data = try Data(contentsOf: out)
      precondition(!data.isEmpty)
      if action == .resize { precondition(NSBitmapImageRep(data: data)?.pixelsWide == 1600) }
      if action == .zip { precondition(data.starts(with: [80, 75])) }
      print("PASS", out.lastPathComponent)
    }
    let after = try Data(contentsOf: file)
    precondition(original == after)
    let pdf = dir.appendingPathComponent("doc.pdf")
    let doc = PDFDocument()
    doc.insert(PDFPage(image: NSImage(contentsOf: file)!)!, at: 0)
    precondition(doc.write(to: pdf))
    let merged = try await Engine.render(.merge, [pdf, pdf])[0]
    precondition(PDFDocument(url: merged)?.pageCount == 2)
    let rotated = try await Engine.render(.rotate, [pdf])[0]
    precondition(PDFDocument(url: rotated)?.page(at: 0)?.rotation == 90)
    let page = try await Engine.render(.page, [pdf])[0]
    precondition(NSImage(contentsOf: page) != nil)
    print("PASS PDF merge, rotate, thumbnail")
    if CommandLine.arguments.count > 1 {
      let video = dir.appendingPathComponent("clip.mov")
      try FileManager.default.copyItem(
        at: URL(fileURLWithPath: CommandLine.arguments[1]), to: video)
      for action: Action in [.movie, .hd, .sound] {
        let out = try await Engine.render(action, [video])[0]
        let duration = try await AVURLAsset(url: out).load(.duration)
        precondition(duration.seconds > 0)
        print("PASS", out.lastPathComponent)
      }
    }
  }
}
