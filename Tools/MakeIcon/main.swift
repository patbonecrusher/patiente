// Draws the app icon: three cards fanned on green felt.
// usage: swift run MakeIcon App/Assets.xcassets/AppIcon.appiconset/AppIcon.png [--mac]
// With --mac the felt is a rounded tile inset on a clear square, as macOS icons are drawn.
import AppKit
import CoreGraphics
import ImageIO

let args = CommandLine.arguments
guard args.count > 1 else { print("usage: MakeIcon <out.png>"); exit(2) }

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}
let space = CGColorSpace(name: CGColorSpace.sRGB)!
func gradient(_ colors: [CGColor]) -> CGGradient { CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil)! }

let mac = args.contains("--mac")
guard let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                          bitmapInfo: (mac ? CGImageAlphaInfo.premultipliedLast : CGImageAlphaInfo.noneSkipLast).rawValue) else { exit(2) }

if mac {
    // The standard macOS grid: an 824-point tile with a soft shadow, everything drawn inside it.
    let tile = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 185, cornerHeight: 185, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: rgb(0, 0.35))
    ctx.addPath(tile); ctx.setFillColor(rgb(0x0F3B2A)); ctx.fillPath()
    ctx.restoreGState()
    ctx.addPath(tile); ctx.clip()
    ctx.translateBy(x: 512, y: 512); ctx.scaleBy(x: 824 / 1024, y: 824 / 1024); ctx.translateBy(x: -512, y: -512)
}

// Felt, darker towards the corners. iOS rounds the corners itself, so the tile fills the image.
ctx.drawRadialGradient(gradient([rgb(0x2F8A64), rgb(0x0F3B2A)]), startCenter: CGPoint(x: 512, y: 560), startRadius: 0, endCenter: CGPoint(x: 512, y: 512), endRadius: 760, options: [.drawsAfterEndLocation])

/// Text centred on a point, in the current transform.
func draw(_ text: String, size: CGFloat, color: CGColor, at point: CGPoint, weight: NSFont.Weight = .bold) {
    let font = NSFont.systemFont(ofSize: size, weight: weight)
    let string = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: NSColor(cgColor: color)!])
    let line = CTLineCreateWithAttributedString(string)
    let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
    ctx.textPosition = CGPoint(x: point.x - bounds.midX, y: point.y - bounds.midY)
    CTLineDraw(line, ctx)
}

/// A card standing on its bottom centre, turned by `angle` radians.
func card(rank: String, suit: String, red: Bool, angle: CGFloat, center: CGPoint) {
    let w: CGFloat = 360, h: CGFloat = 504
    ctx.saveGState()
    ctx.translateBy(x: center.x, y: center.y)
    ctx.rotate(by: angle)
    let rect = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
    let path = CGPath(roundedRect: rect, cornerWidth: 36, cornerHeight: 36, transform: nil)
    ctx.setShadow(offset: CGSize(width: 0, height: -16), blur: 36, color: rgb(0, 0.5))
    ctx.addPath(path); ctx.setFillColor(rgb(0xFFFDF7)); ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    ctx.addPath(path); ctx.setStrokeColor(rgb(0, 0.15)); ctx.setLineWidth(4); ctx.strokePath()
    let ink = red ? rgb(0xC8282E) : rgb(0x17171A)
    draw(rank, size: 110, color: ink, at: CGPoint(x: -w / 2 + 70, y: h / 2 - 78))
    draw(suit, size: 84, color: ink, at: CGPoint(x: -w / 2 + 70, y: h / 2 - 172))
    draw(suit, size: 250, color: ink, at: CGPoint(x: 10, y: -40))
    ctx.restoreGState()
}

card(rank: "K", suit: "♣", red: false, angle: 0.36, center: CGPoint(x: 370, y: 470))
card(rank: "Q", suit: "♦", red: true, angle: 0, center: CGPoint(x: 512, y: 520))
card(rank: "A", suit: "♠", red: false, angle: -0.36, center: CGPoint(x: 654, y: 470))

guard let image = ctx.makeImage(),
      let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: args[1]) as CFURL, "public.png" as CFString, 1, nil) else { exit(2) }
CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else { exit(2) }
