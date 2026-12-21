import Foundation

let root = URL(fileURLWithPath: "build/RazexHalo.app")
let appBundle = Bundle(url: root)!
var keys = Set<String>()
for language in ["en", "ru"] {
  let folder = appBundle.url(forResource: language, withExtension: "lproj")!
  let localized = Bundle(url: folder)!
  let data = try Data(contentsOf: folder.appendingPathComponent("Localizable.strings"))
  let map = try PropertyListSerialization.propertyList(from: data, format: nil) as! [String: String]
  if !keys.isEmpty { precondition(keys == Set(map.keys)) }
  keys = Set(map.keys)
  precondition(map.values.allSatisfy { !$0.isEmpty })
  precondition(
    localized.localizedString(forKey: "Settings", value: nil, table: nil)
      == (language == "en" ? "Settings" : "Настройки"))
  precondition(map["Files · %lld"]!.contains("%lld"))
  print("PASS", language, keys.count, "strings")
}
