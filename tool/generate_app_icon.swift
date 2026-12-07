// アプリアイコンをベクターから直接描画して PNG を書き出すスクリプト。
// 各サイズを縮小ではなく個別に描画するので、小さいサイズでもにじまない。
//
// 使い方(どこから実行してもよい):
//   swift tool/generate_app_icon.swift                  # アイコンを全サイズ書き出す
//   swift tool/generate_app_icon.swift --preview <dir>  # 確認用に3サイズだけ <dir> へ書き出す
//
// デザイン:
//   - 背景: アプリのシードカラー(#3F51B5)を軸にしたインディゴのグラデーション
//   - 中央: 白いパスワード入力欄(ピル型)と、伏せ字の「✱✱✱」
//   - 右上: 「生成」を表すきらめき
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let canvas: CGFloat = 1024

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
  CGColor(
    srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
    green: CGFloat((hex >> 8) & 0xFF) / 255,
    blue: CGFloat(hex & 0xFF) / 255,
    alpha: alpha)
}

/// 4方向に尖ったきらめき。
func sparkle(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, r: CGFloat) {
  let k = r * 0.17
  let path = CGMutablePath()
  path.move(to: CGPoint(x: cx, y: cy - r))
  path.addQuadCurve(to: CGPoint(x: cx + r, y: cy), control: CGPoint(x: cx + k, y: cy - k))
  path.addQuadCurve(to: CGPoint(x: cx, y: cy + r), control: CGPoint(x: cx + k, y: cy + k))
  path.addQuadCurve(to: CGPoint(x: cx - r, y: cy), control: CGPoint(x: cx - k, y: cy + k))
  path.addQuadCurve(to: CGPoint(x: cx, y: cy - r), control: CGPoint(x: cx - k, y: cy - k))
  path.closeSubpath()
  ctx.addPath(path)
  ctx.fillPath()
}

/// 6本腕のアスタリスク(伏せ字)。
func asterisk(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, r: CGFloat, width: CGFloat) {
  ctx.setLineWidth(width)
  ctx.setLineCap(.round)
  for deg in [90.0, 30.0, -30.0] {
    let a = CGFloat(deg) * .pi / 180
    ctx.move(to: CGPoint(x: cx - cos(a) * r, y: cy - sin(a) * r))
    ctx.addLine(to: CGPoint(x: cx + cos(a) * r, y: cy + sin(a) * r))
  }
  ctx.strokePath()
}

func render(size: Int) -> CGImage {
  let ctx = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    // App Store のアイコンは透過不可なのでアルファなしで書き出す。
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
  ctx.interpolationQuality = .high
  ctx.setShouldAntialias(true)

  // 1024 基準の座標系・y 軸下向きにそろえる。
  let s = CGFloat(size) / canvas
  ctx.translateBy(x: 0, y: CGFloat(size))
  ctx.scaleBy(x: s, y: -s)

  let space = CGColorSpace(name: CGColorSpace.sRGB)!

  // 背景: 左上が明るく右下が深いインディゴ。
  let bg = CGGradient(
    colorsSpace: space, colors: [rgb(0x6878E8), rgb(0x3F51B5), rgb(0x283593)] as CFArray,
    locations: [0, 0.55, 1])!
  ctx.drawLinearGradient(
    bg, start: CGPoint(x: 0, y: 0), end: CGPoint(x: canvas, y: canvas), options: [])

  // 上部のやわらかいハイライトで奥行きを出す。
  let glow = CGGradient(
    colorsSpace: space, colors: [rgb(0xFFFFFF, 0.18), rgb(0xFFFFFF, 0)] as CFArray,
    locations: [0, 1])!
  ctx.drawRadialGradient(
    glow, startCenter: CGPoint(x: 360, y: 120), startRadius: 0,
    endCenter: CGPoint(x: 360, y: 120), endRadius: 760, options: [])

  // パスワード入力欄(影つきの白いピル)。
  let field = CGRect(x: 132, y: 490, width: 760, height: 280)
  let fieldPath = CGPath(
    roundedRect: field, cornerWidth: 140, cornerHeight: 140, transform: nil)
  ctx.saveGState()
  // 影のずらし量は反転前の座標(y 軸上向き)で効くので、下に落とすには負の値にする。
  ctx.setShadow(offset: CGSize(width: 0, height: -24 * s), blur: 56 * s, color: rgb(0x10164A, 0.45))
  ctx.addPath(fieldPath)
  ctx.setFillColor(rgb(0xFFFFFF))
  ctx.fillPath()
  ctx.restoreGState()

  // 伏せ字 ✱✱✱
  ctx.setStrokeColor(rgb(0x3F51B5))
  for x in [322.0, 512.0, 702.0] {
    asterisk(ctx, cx: CGFloat(x), cy: field.midY, r: 62, width: 44)
  }

  // 生成を表すきらめき(大小2つ)。
  ctx.setFillColor(rgb(0xFFFFFF))
  sparkle(ctx, cx: 806, cy: 336, r: 128)
  ctx.setFillColor(rgb(0xFFFFFF, 0.85))
  sparkle(ctx, cx: 638, cy: 278, r: 50)

  return ctx.makeImage()!
}

func fail(_ message: String) -> Never {
  FileHandle.standardError.write(Data("error: \(message)\n".utf8))
  exit(1)
}

func write(_ image: CGImage, to url: URL) {
  let dir = url.deletingLastPathComponent()
  var isDir: ObjCBool = false
  guard FileManager.default.fileExists(atPath: dir.path, isDirectory: &isDir), isDir.boolValue
  else { fail("output folder not found: \(dir.path)") }
  guard
    let dest = CGImageDestinationCreateWithURL(
      url as CFURL, UTType.png.identifier as CFString, 1, nil)
  else { fail("cannot write \(url.path)") }
  CGImageDestinationAddImage(dest, image, nil)
  guard CGImageDestinationFinalize(dest) else { fail("cannot write \(url.path)") }
}

// 実行場所に関係なく、このスクリプトの場所からリポジトリのルートを決める。
let repoRoot = URL(fileURLWithPath: #filePath).standardizedFileURL
  .deletingLastPathComponent().deletingLastPathComponent()
let iosDir = repoRoot.appendingPathComponent("ios/Runner/Assets.xcassets/AppIcon.appiconset")
let iosIcons: [(String, Int)] = [
  ("Icon-App-20x20@1x.png", 20), ("Icon-App-20x20@2x.png", 40), ("Icon-App-20x20@3x.png", 60),
  ("Icon-App-29x29@1x.png", 29), ("Icon-App-29x29@2x.png", 58), ("Icon-App-29x29@3x.png", 87),
  ("Icon-App-40x40@1x.png", 40), ("Icon-App-40x40@2x.png", 80), ("Icon-App-40x40@3x.png", 120),
  ("Icon-App-60x60@2x.png", 120), ("Icon-App-60x60@3x.png", 180),
  ("Icon-App-76x76@1x.png", 76), ("Icon-App-76x76@2x.png", 152),
  ("Icon-App-83.5x83.5@2x.png", 167),
  ("Icon-App-1024x1024@1x.png", 1024),
]

let usage = "usage: swift tool/generate_app_icon.swift [--preview <dir>]"
let args = Array(CommandLine.arguments.dropFirst())
switch args.count {
case 0:
  for (name, size) in iosIcons {
    write(render(size: size), to: iosDir.appendingPathComponent(name))
  }
  write(render(size: 1024), to: repoRoot.appendingPathComponent("assets/icon/icon.png"))
  print("wrote \(iosIcons.count) iOS icons and assets/icon/icon.png")
case 2 where args[0] == "--preview":
  // 確認用: 指定フォルダに 1024 と 180 と 58 だけ書き出す。
  let outDir = URL(fileURLWithPath: args[1])
  for size in [1024, 180, 58] {
    write(render(size: size), to: outDir.appendingPathComponent("icon-\(size).png"))
  }
  print("wrote previews to \(outDir.path)")
default:
  fail(usage)
}
