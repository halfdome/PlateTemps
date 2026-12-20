import AppKit
import CoreGraphics

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
for n in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let side = n * scale
    let cg = CGContext(
      data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    cg.scaleBy(x: CGFloat(side) / 1024, y: CGFloat(side) / 1024)
    let box = CGPath(
      roundedRect: CGRect(x: 90, y: 90, width: 844, height: 844), cornerWidth: 192,
      cornerHeight: 192, transform: nil)
    func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> CGColor {
      CGColor(red: r, green: g, blue: b, alpha: 1)
    }
    cg.saveGState()
    cg.setShadow(
      offset: CGSize(width: 0, height: -12), blur: 18, color: CGColor(gray: 0, alpha: 0.26))
    cg.addPath(box)
    cg.fillPath()
    cg.restoreGState()
    cg.addPath(box)
    cg.clip()
    let grad = CGGradient(
      colorsSpace: CGColorSpaceCreateDeviceRGB(),
      colors: [color(0.07, 0.28, 0.32), color(0.02, 0.08, 0.16)] as CFArray, locations: [0, 1])!
    cg.drawLinearGradient(
      grad, start: CGPoint(x: 380, y: 945), end: CGPoint(x: 640, y: 86), options: [])
    cg.setLineJoin(.round)
    cg.setLineCap(.round)
    for i in 0...2 {
      let y = CGFloat(355 + 80 * i)
      cg.move(to: CGPoint(x: 222, y: y))
      cg.addLine(to: CGPoint(x: 512, y: y + 134))
      cg.addLine(to: CGPoint(x: 802, y: y))
      cg.addLine(to: CGPoint(x: 512, y: y - 134))
      cg.closePath()
      cg.setLineWidth(40)
      cg.setStrokeColor(i == 2 ? color(0.61, 1, 0.91) : color(0.09, 0.75, 0.64))
      cg.setFillColor(color(0.01, 0.20, 0.24))
      cg.drawPath(using: .fillStroke)
    }
    for x in [408, 512, 616] {
      let a = CGFloat(x)
      let y: CGFloat = (x == 512 ? 568 : 523)
      cg.move(to: CGPoint(x: a, y: y))
      cg.addCurve(
        to: CGPoint(x: a, y: y + 206), control1: CGPoint(x: a + 57, y: y + 91),
        control2: CGPoint(x: a - 57, y: y + 100))
      cg.setLineWidth(84)
      cg.setStrokeColor(color(0.04, 0.2, 0.23))
      cg.strokePath()
      cg.move(to: CGPoint(x: a, y: y))
      cg.addCurve(
        to: CGPoint(x: a, y: y + 206), control1: CGPoint(x: a + 57, y: y + 91),
        control2: CGPoint(x: a - 57, y: y + 100))
      cg.setLineWidth(43)
      cg.setStrokeColor(color(1, 0.66, 0.28))
      cg.strokePath()
    }
    let img = NSBitmapImageRep(cgImage: cg.makeImage()!)
    try img.representation(using: .png, properties: [:])!.write(
      to: folder.appendingPathComponent("icon_\(n)x\(n)" + (scale == 2 ? "@2x" : "") + ".png"))
  }
}

// Bundle the PNG representations using Apple's ICNS chunk layout.
func chunk(_ key: String, _ content: Data) -> Data {
  var length = UInt32(content.count + 8).bigEndian
  return Data(key.utf8) + withUnsafeBytes(of: &length) { Data($0) } + content
}
var contents = Data()
let entries = [
  ("icp4", "16x16"), ("ic11", "16x16@2x"), ("icp5", "32x32"), ("ic12", "32x32@2x"),
  ("ic07", "128x128"), ("ic13", "128x128@2x"), ("ic08", "256x256"), ("ic14", "256x256@2x"),
  ("ic09", "512x512"), ("ic10", "512x512@2x"),
]
for (code, name) in entries {
  let image = try Data(contentsOf: folder.appendingPathComponent("icon_" + name + ".png"))
  contents.append(chunk(code, image))
}
try chunk("icns", contents).write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
