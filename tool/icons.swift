// Zeichnet App-Symbol und Startbild für iOS und Android. Nur auf dem Mac:
//   swift tool/icons.swift
// aus dem Projektordner aufrufen.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
  CGColor(
    srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
    blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

struct Style {
  var top = rgb(0x6FB0FF)
  var bottom = rgb(0x2F6BFF)
  var rest = rgb(0xFFFFFF, 0.2)
  var needle = rgb(0xFFFFFF)
}

let space = CGColorSpace(name: CGColorSpace.sRGB)!

func mix(_ a: CGColor, _ b: CGColor, _ t: CGFloat) -> CGColor {
  let x = a.components!, y = b.components!
  return CGColor(
    srgbRed: x[0] + (y[0] - x[0]) * t, green: x[1] + (y[1] - x[1]) * t,
    blue: x[2] + (y[2] - x[2]) * t, alpha: x[3] + (y[3] - x[3]) * t)
}

/// Tacho aus kräftigen Strichen, [size] ist der Durchmesser.
func dial(_ c: CGContext, center: CGPoint, size: CGFloat, style: Style) {
  let r = size / 2
  let ticks = 11, active = 7
  let start = CGFloat.pi * 1.2, sweep = CGFloat.pi * 1.4
  c.setLineCap(.round)
  func line(_ angle: CGFloat, _ from: CGFloat, _ to: CGFloat, _ width: CGFloat, _ color: CGColor) {
    let d = CGPoint(x: cos(angle), y: sin(angle))
    c.setStrokeColor(color)
    c.setLineWidth(width * r)
    c.move(to: CGPoint(x: center.x + d.x * from * r, y: center.y + d.y * from * r))
    c.addLine(to: CGPoint(x: center.x + d.x * to * r, y: center.y + d.y * to * r))
    c.strokePath()
  }
  for i in 0..<ticks {
    let t = CGFloat(i) / CGFloat(ticks - 1)
    let color =
      i < active ? mix(style.bottom, style.top, CGFloat(i) / CGFloat(active - 1)) : style.rest
    line(start - sweep * t, 0.7, 0.93, 0.13, color)
  }
  line(start - sweep * (CGFloat(active) - 0.5) / CGFloat(ticks - 1), 0, 0.56, 0.11, style.needle)
  c.setFillColor(style.needle)
  let hub = 0.13 * r
  c.fillEllipse(in: CGRect(x: center.x - hub, y: center.y - hub, width: hub * 2, height: hub * 2))
}

/// [scale] ist der Anteil des Tachos an der Bildbreite.
func render(_ px: Int, scale: CGFloat, style: Style = Style(), background: Bool, round: Bool = false)
  -> CGImage
{
  let opaque = background && !round
  let c = CGContext(
    data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0, space: space,
    bitmapInfo: opaque
      ? CGImageAlphaInfo.noneSkipLast.rawValue : CGImageAlphaInfo.premultipliedLast.rawValue)!
  let s = CGFloat(px)
  if background {
    if round {
      c.addPath(
        CGPath(
          roundedRect: CGRect(x: 0, y: 0, width: s, height: s), cornerWidth: s * 0.22,
          cornerHeight: s * 0.22, transform: nil))
      c.clip()
    }
    let g = CGGradient(
      colorsSpace: space, colors: [rgb(0x1D3A78), rgb(0x0A1020)] as CFArray, locations: [0, 1])!
    c.drawLinearGradient(
      g, start: CGPoint(x: s, y: s), end: CGPoint(x: s * 0.15, y: 0),
      options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
  }
  // Der Bogen ist unten offen, deshalb optisch etwas tiefer setzen.
  dial(c, center: CGPoint(x: s / 2, y: s * (0.5 - 0.06 * scale)), size: s * scale, style: style)
  return c.makeImage()!
}

func save(_ image: CGImage, _ path: String) {
  let url = URL(fileURLWithPath: path)
  try! FileManager.default.createDirectory(
    at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
  let d = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
  CGImageDestinationAddImage(d, image, nil)
  precondition(CGImageDestinationFinalize(d), path)
}

let white = rgb(0xFFFFFF)
let mono = Style(top: white, bottom: white, rest: rgb(0xFFFFFF, 0.35), needle: white)
let onLight = Style(
  top: rgb(0x4C8DFF), bottom: rgb(0x1259D6), rest: rgb(0x12161C, 0.14), needle: rgb(0x12161C))

let icon = "ios/Runner/Assets.xcassets/AppIcon.appiconset"
save(render(1024, scale: 0.72, background: true), "\(icon)/AppIcon.png")
save(render(1024, scale: 0.72, background: false), "\(icon)/AppIcon-Dark.png")
save(render(1024, scale: 0.72, style: mono, background: false), "\(icon)/AppIcon-Tinted.png")

let launch = "ios/Runner/Assets.xcassets/LaunchImage.imageset"
for (suffix, factor) in [("", 1), ("@2x", 2), ("@3x", 3)] {
  save(render(140 * factor, scale: 0.96, style: onLight, background: false), "\(launch)/LaunchImage\(suffix).png")
  save(render(140 * factor, scale: 0.96, background: false), "\(launch)/LaunchImage-Dark\(suffix).png")
}

let res = "android/app/src/main/res"
for (name, factor) in [("mdpi", 1.0), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)] {
  save(render(Int(48 * factor), scale: 0.72, background: true, round: true), "\(res)/mipmap-\(name)/ic_launcher.png")
  // Adaptiv: 108 dp, davon sind nur die mittleren 66 dp sicher sichtbar.
  save(render(Int(108 * factor), scale: 0.5, background: false), "\(res)/mipmap-\(name)/ic_launcher_foreground.png")
  save(render(Int(108 * factor), scale: 0.5, style: mono, background: false), "\(res)/mipmap-\(name)/ic_launcher_monochrome.png")
}
