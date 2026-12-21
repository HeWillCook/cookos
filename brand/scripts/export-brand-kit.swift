#!/usr/bin/env swift
// Generates the complete Precision Forge (D3.0) production PNG & ICO brand kit into brand/exports/.
import AppKit
import CoreGraphics
import Foundation

let rootDir: String = {
    if CommandLine.arguments.count > 1 { return CommandLine.arguments[1] }
    return FileManager.default.currentDirectoryPath
}()
let outDir = URL(fileURLWithPath: rootDir).appendingPathComponent("brand/exports")
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let srgb = CGColorSpace(name: CGColorSpace.sRGB)!

func cgColor(_ hex: UInt32, _ a: CGFloat = 1.0) -> CGColor {
    let r = CGFloat((hex >> 16) & 0xFF) / 255.0
    let g = CGFloat((hex >> 8) & 0xFF) / 255.0
    let b = CGFloat(hex & 0xFF) / 255.0
    return CGColor(colorSpace: srgb, components: [r, g, b, a])!
}

func nsColor(_ hex: UInt32, _ a: CGFloat = 1.0) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
        green: CGFloat((hex >> 8) & 0xFF) / 255.0,
        blue: CGFloat(hex & 0xFF) / 255.0,
        alpha: a
    )
}

func makeContext(width: Int, height: Int) -> CGContext {
    let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: srgb,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    // Top-left coordinate system matching SVG
    ctx.translateBy(x: 0, y: CGFloat(height))
    ctx.scaleBy(x: 1, y: -1)
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    return ctx
}

func pngData(from ctx: CGContext) -> Data {
    let img = ctx.makeImage()!
    let rep = NSBitmapImageRep(cgImage: img)
    return rep.representation(using: .png, properties: [:])!
}

func writePNG(_ ctx: CGContext, name: String) throws -> Data {
    let data = pngData(from: ctx)
    let url = outDir.appendingPathComponent(name)
    try data.write(to: url)
    print("  wrote \(name) (\(data.count) bytes)")
    return data
}

func fillRounded(_ ctx: CGContext, rect: CGRect, radius: CGFloat, color: CGColor) {
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.setFillColor(color)
    ctx.addPath(path)
    ctx.fillPath()
}

/// Draw the locked D3.0 Layered Cuff mark inside a square `frame` (64x64 coordinate space).
func drawD3Mark(_ ctx: CGContext, in frame: CGRect, light: Bool = false, drawTile: Bool = true, tileRadiusRatio: CGFloat = 14.0 / 64.0) {
    ctx.saveGState()
    ctx.translateBy(x: frame.minX, y: frame.minY)
    let s = frame.width / 64.0
    ctx.scaleBy(x: s, y: s)

    let tileBg = light ? cgColor(0xF4F5F7) : cgColor(0x181B20)
    let hatCol = light ? cgColor(0x181B20) : cgColor(0xF1F3F5)
    let cutCol = tileBg
    let steel  = light ? cgColor(0x4C6B8A) : cgColor(0x9BB4CE)
    let red    = light ? cgColor(0xC52E23) : cgColor(0xE84438)
    let cobalt = light ? cgColor(0x2864D6) : cgColor(0x4F8DFF)

    if drawTile {
        if tileRadiusRatio > 0 {
            fillRounded(ctx, rect: CGRect(x: 0, y: 0, width: 64, height: 64), radius: 64 * tileRadiusRatio, color: tileBg)
        } else {
            ctx.setFillColor(tileBg)
            ctx.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
        }
    }

    // Chef toque dome (3 puffs + torso)
    ctx.setFillColor(hatCol)
    ctx.fillEllipse(in: CGRect(x: 10.0, y: 15.6, width: 17.0, height: 17.0))
    ctx.fillEllipse(in: CGRect(x: 22.0, y: 11.0, width: 20.0, height: 20.0))
    ctx.fillEllipse(in: CGRect(x: 37.0, y: 15.6, width: 17.0, height: 17.0))
    ctx.fill(CGRect(x: 13.0, y: 24.0, width: 38.0, height: 16.2))

    // Two crown pleat notches
    ctx.setStrokeColor(cutCol)
    ctx.setLineWidth(2.1)
    ctx.setLineCap(.round)
    ctx.move(to: CGPoint(x: 23.2, y: 15.2)); ctx.addLine(to: CGPoint(x: 24.2, y: 20.0))
    ctx.move(to: CGPoint(x: 40.8, y: 15.2)); ctx.addLine(to: CGPoint(x: 39.8, y: 20.0))
    ctx.strokePath()

    // Sharp W cutout
    ctx.setLineWidth(3.3)
    ctx.setLineCap(.square)
    ctx.setLineJoin(.bevel)
    ctx.move(to: CGPoint(x: 17.2, y: 24.0))
    ctx.addLine(to: CGPoint(x: 20.6, y: 35.8))
    ctx.addLine(to: CGPoint(x: 24.7, y: 27.3))
    ctx.addLine(to: CGPoint(x: 28.8, y: 35.8))
    ctx.addLine(to: CGPoint(x: 32.2, y: 24.0))
    ctx.strokePath()

    // Sharp C cutout (opening to the right; flipped Y means +angle goes clockwise visually)
    ctx.setLineCap(.butt)
    ctx.addArc(center: CGPoint(x: 42.5, y: 30.1), radius: 5.8, startAngle: 44 * .pi / 180, endAngle: 316 * .pi / 180, clockwise: false)
    ctx.strokePath()

    // Layered Cool Steel trim seam + Split Swiss Scarlet & Electric Cobalt cuff
    fillRounded(ctx, rect: CGRect(x: 13.0, y: 42.8, width: 38.0, height: 2.4), radius: 1.0, color: steel)
    fillRounded(ctx, rect: CGRect(x: 13.0, y: 47.2, width: 27.0, height: 5.4), radius: 1.2, color: red)
    fillRounded(ctx, rect: CGRect(x: 42.5, y: 47.2, width: 8.5, height: 5.4), radius: 1.2, color: cobalt)

    ctx.restoreGState()
}

/// Draw the locked C3 Stepped Steel Terraces Precision Forge background.
func drawTerraceBackground(_ ctx: CGContext, width: CGFloat, height: CGFloat, includeStripe: Bool = true) {
    let sx = width / 700.0
    let sy = height / 360.0
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * sx, y: y * sy) }

    // 1. Deep atmospheric slate sky (#0B0D10 -> #131923 -> #18212E)
    let sky = CGGradient(
        colorsSpace: srgb,
        colors: [cgColor(0x0B0D10), cgColor(0x131923), cgColor(0x18212E)] as CFArray,
        locations: [0.0, 0.68, 1.0]
    )!
    ctx.drawLinearGradient(sky, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: height), options: [])

    // 2. Valley cleft atmospheric bloom (Electric Cobalt + subtle Swiss Scarlet)
    let center = CGPoint(x: width * 0.46, y: height * 0.72)
    let bloom = CGGradient(
        colorsSpace: srgb,
        colors: [cgColor(0x4F8DFF, 0.25), cgColor(0xE84438, 0.12), cgColor(0x101215, 0.0)] as CFArray,
        locations: [0.0, 0.50, 1.0]
    )!
    ctx.drawRadialGradient(bloom, startCenter: center, startRadius: 0, endCenter: center, endRadius: max(width, height) * 0.48, options: [])

    func fillPoly(_ pts: [(CGFloat, CGFloat)], color: CGColor) {
        ctx.setFillColor(color)
        ctx.beginPath()
        for (idx, p) in pts.enumerated() {
            if idx == 0 { ctx.move(to: pt(p.0, p.1)) } else { ctx.addLine(to: pt(p.0, p.1)) }
        }
        ctx.closePath()
        ctx.fillPath()
    }

    func strokeSeg(_ a: (CGFloat, CGFloat), _ b: (CGFloat, CGFloat), color: CGColor, lw: CGFloat) {
        ctx.setStrokeColor(color)
        ctx.setLineWidth(lw)
        ctx.setLineCap(.butt)
        ctx.move(to: pt(a.0, a.1))
        ctx.addLine(to: pt(b.0, b.1))
        ctx.strokePath()
    }

    // 3. Clean left dark slope
    fillPoly([(0, 220), (315, 296), (315, 360), (0, 360)], color: cgColor(0x101318))

    // 4. Right stepped architectural steel terraces (5 broad machined ledges)
    fillPoly([(315, 296), (700, 150), (700, 360), (315, 360)], color: cgColor(0x18202B))
    fillPoly([(348, 314), (700, 180), (700, 360), (348, 360)], color: cgColor(0x151C26))
    fillPoly([(384, 332), (700, 212), (700, 360), (384, 360)], color: cgColor(0x121821))
    fillPoly([(424, 350), (700, 245), (700, 360), (424, 360)], color: cgColor(0x0F141B))
    fillPoly([(480, 360), (700, 278), (700, 360)], color: cgColor(0x0C1015))

    // 5. Crisp illuminated terrace edges
    let lwScale = max(1.0, width / 900.0)
    strokeSeg((0, 220), (315, 296), color: cgColor(0xE84438, 0.64), lw: 1.7 * lwScale)
    strokeSeg((315, 296), (700, 150), color: cgColor(0x4F8DFF, 0.74), lw: 1.8 * lwScale)
    strokeSeg((348, 314), (700, 180), color: cgColor(0x9BB4CE, 0.22), lw: 1.05 * lwScale)
    strokeSeg((384, 332), (700, 212), color: cgColor(0x9BB4CE, 0.16), lw: 1.05 * lwScale)
    strokeSeg((424, 350), (700, 245), color: cgColor(0x68C7E8, 0.22), lw: 1.05 * lwScale)

    // 6. Subtle top dark fade for menu-bar clarity or top 4px Precision Forge stripe
    if includeStripe {
        let h: CGFloat = max(4, round(height * 0.008))
        let segs: [(CGFloat, UInt32)] = [
            (0.24, 0xE84438),
            (0.34, 0x9BB4CE),
            (0.18, 0x4F8DFF),
            (0.13, 0x68C7E8),
            (0.11, 0x9B8AFF)
        ]
        var x: CGFloat = 0
        for (pct, hex) in segs {
            let sw = width * pct
            ctx.setFillColor(cgColor(hex))
            ctx.fill(CGRect(x: x, y: 0, width: sw + 0.5, height: h))
            x += sw
        }
    } else {
        let topFade = CGGradient(
            colorsSpace: srgb,
            colors: [cgColor(0x0A0C0F, 0.88), cgColor(0x0B0D10, 0.0)] as CFArray,
            locations: [0.0, 1.0]
        )!
        ctx.drawLinearGradient(topFade, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: height * 0.14), options: [])
    }
}

func drawText(_ text: String, at point: CGPoint, font: NSFont, color: NSColor, in ctx: CGContext, maxWidth: CGFloat? = nil, tracking: CGFloat = 0) {
    NSGraphicsContext.saveGraphicsState()
    let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: true)
    NSGraphicsContext.current = nsCtx
    var attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color,
    ]
    if tracking != 0 {
        attrs[.kern] = tracking
    }
    let str = NSAttributedString(string: text, attributes: attrs)
    if let mw = maxWidth {
        str.draw(with: CGRect(x: point.x, y: point.y, width: mw, height: 600), options: [.usesLineFragmentOrigin, .usesFontLeading])
    } else {
        str.draw(at: point)
    }
    NSGraphicsContext.restoreGraphicsState()
}

func monoFont(size: CGFloat, weight: NSFont.Weight = .medium) -> NSFont {
    if let f = NSFont(name: "JetBrainsMono-Medium", size: size) { return f }
    return NSFont.monospacedSystemFont(ofSize: size, weight: weight)
}

func displayFont(size: CGFloat, weight: NSFont.Weight = .bold) -> NSFont {
    return NSFont.systemFont(ofSize: size, weight: weight)
}

/// Pack multiple PNG frames into a standard multi-size Windows/browser `.ico` file.
func buildICO(frames: [(size: Int, png: Data)]) -> Data {
    var out = Data()
    func appendU16(_ v: UInt16) { var le = v.littleEndian; out.append(Data(bytes: &le, count: 2)) }
    func appendU32(_ v: UInt32) { var le = v.littleEndian; out.append(Data(bytes: &le, count: 4)) }

    appendU16(0) // reserved
    appendU16(1) // type = ICO
    appendU16(UInt16(frames.count))

    var offset = UInt32(6 + frames.count * 16)
    for f in frames {
        let dim = f.size >= 256 ? UInt8(0) : UInt8(f.size)
        out.append(dim)
        out.append(dim)
        out.append(0) // color palette
        out.append(0) // reserved
        appendU16(1)  // planes
        appendU16(32) // bpp
        appendU32(UInt32(f.png.count))
        appendU32(offset)
        offset += UInt32(f.png.count)
    }
    for f in frames {
        out.append(f.png)
    }
    return out
}

print("Exporting Precision Forge (D3.0) brand kit -> \(outDir.path)")

// 1. Favicons & App Icons
var icoFrames: [(Int, Data)] = []
for size in [16, 32, 48] {
    let ctx = makeContext(width: size, height: size)
    drawD3Mark(ctx, in: CGRect(x: 0, y: 0, width: size, height: size), light: false, drawTile: true)
    let data = pngData(from: ctx)
    icoFrames.append((size, data))
    if size == 16 || size == 32 {
        try data.write(to: outDir.appendingPathComponent("favicon-\(size).png"))
        print("  wrote favicon-\(size).png (\(data.count) bytes)")
    }
}
let icoData = buildICO(frames: icoFrames)
try icoData.write(to: outDir.appendingPathComponent("favicon.ico"))
print("  wrote favicon.ico (\(icoData.count) bytes)")

for (size, name) in [(128, "email-mark-128.png"), (180, "apple-touch-icon.png"), (192, "icon-192.png"), (512, "icon-512.png")] {
    let ctx = makeContext(width: size, height: size)
    drawD3Mark(ctx, in: CGRect(x: 0, y: 0, width: size, height: size), light: false, drawTile: true)
    _ = try writePNG(ctx, name: name)
}

// 2. Square Avatars (full-bleed so circle or squircle crops never clip corners)
for (isLight, name) in [(false, "avatar-dark-1024.png"), (true, "avatar-light-1024.png")] {
    let size = 1024
    let ctx = makeContext(width: size, height: size)
    ctx.setFillColor(isLight ? cgColor(0xF4F5F7) : cgColor(0x181B20))
    ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
    let pad: CGFloat = 112
    drawD3Mark(ctx, in: CGRect(x: pad, y: pad, width: CGFloat(size) - pad * 2, height: CGFloat(size) - pad * 2), light: isLight, drawTile: false)
    _ = try writePNG(ctx, name: name)
}

// 3. LinkedIn Banner (1584x396) — safe bottom-left clearance for avatar overlap
do {
    let w = 1584, h = 396
    let ctx = makeContext(width: w, height: h)
    drawTerraceBackground(ctx, width: CGFloat(w), height: CGFloat(h), includeStripe: true)

    let markSize: CGFloat = 118
    let markOrigin = CGPoint(x: 560, y: 120)
    drawD3Mark(ctx, in: CGRect(origin: markOrigin, size: CGSize(width: markSize, height: markSize)))
    drawText("HeWillCook", at: CGPoint(x: 706, y: 126), font: displayFont(size: 56, weight: .bold), color: nsColor(0xF1F3F5), in: ctx, tracking: -1.4)
    drawText("WILL COOK", at: CGPoint(x: 709, y: 198), font: monoFont(size: 20, weight: .semibold), color: nsColor(0x9BB4CE), in: ctx, tracking: 1.5)
    fillRounded(ctx, rect: CGRect(x: 846, y: 209, width: 26, height: 6), radius: 2, color: cgColor(0xE84438))
    fillRounded(ctx, rect: CGRect(x: 877, y: 209, width: 10, height: 6), radius: 2, color: cgColor(0x4F8DFF))
    drawText("hewillcook.com", at: CGPoint(x: 904, y: 198), font: monoFont(size: 20, weight: .medium), color: nsColor(0x68C7E8), in: ctx)

    drawText("Systems, software craft, and CookOS", at: CGPoint(x: 709, y: 242), font: displayFont(size: 21, weight: .regular), color: nsColor(0x8D97A6), in: ctx)
    _ = try writePNG(ctx, name: "banner-linkedin-1584x396.png")
}

// 4. X / Bluesky Banner (1500x500) — safe bottom-left clearance
do {
    let w = 1500, h = 500
    let ctx = makeContext(width: w, height: h)
    drawTerraceBackground(ctx, width: CGFloat(w), height: CGFloat(h), includeStripe: true)

    let markSize: CGFloat = 126
    drawD3Mark(ctx, in: CGRect(x: 490, y: 158, width: markSize, height: markSize))
    drawText("HeWillCook", at: CGPoint(x: 646, y: 166), font: displayFont(size: 62, weight: .bold), color: nsColor(0xF1F3F5), in: ctx, tracking: -1.6)
    drawText("will cook", at: CGPoint(x: 649, y: 246), font: monoFont(size: 22, weight: .medium), color: nsColor(0x9BB4CE), in: ctx)
    fillRounded(ctx, rect: CGRect(x: 786, y: 258, width: 28, height: 6), radius: 2, color: cgColor(0xE84438))
    fillRounded(ctx, rect: CGRect(x: 820, y: 258, width: 11, height: 6), radius: 2, color: cgColor(0x4F8DFF))
    drawText("cookOS  /  hewillcook.com", at: CGPoint(x: 848, y: 246), font: monoFont(size: 22, weight: .medium), color: nsColor(0x68C7E8), in: ctx)
    _ = try writePNG(ctx, name: "banner-x-1500x500.png")
}

// 5. GitHub Profile README Banner (1280x320)
do {
    let w = 1280, h = 320
    let ctx = makeContext(width: w, height: h)
    drawTerraceBackground(ctx, width: CGFloat(w), height: CGFloat(h), includeStripe: true)

    drawD3Mark(ctx, in: CGRect(x: 84, y: 80, width: 136, height: 136))
    drawText("Will Cook", at: CGPoint(x: 252, y: 86), font: displayFont(size: 58, weight: .bold), color: nsColor(0xF1F3F5), in: ctx, tracking: -1.5)
    drawText("@HeWillCook", at: CGPoint(x: 540, y: 110), font: monoFont(size: 24, weight: .medium), color: nsColor(0xE84438), in: ctx)
    drawText("Building CookOS, owning my own compute, and writing at hewillcook.com", at: CGPoint(x: 254, y: 162), font: displayFont(size: 22, weight: .regular), color: nsColor(0x9BB4CE), in: ctx)

    fillRounded(ctx, rect: CGRect(x: 254, y: 208, width: 72, height: 5), radius: 2, color: cgColor(0xE84438))
    fillRounded(ctx, rect: CGRect(x: 334, y: 208, width: 24, height: 5), radius: 2, color: cgColor(0x4F8DFF))
    fillRounded(ctx, rect: CGRect(x: 366, y: 208, width: 12, height: 5), radius: 2, color: cgColor(0x68C7E8))
    _ = try writePNG(ctx, name: "banner-github-1280x320.png")
}

// 6. OpenGraph / Social Share Card (1200x630)
do {
    let w = 1200, h = 630
    let ctx = makeContext(width: w, height: h)
    drawTerraceBackground(ctx, width: CGFloat(w), height: CGFloat(h), includeStripe: true)

    drawD3Mark(ctx, in: CGRect(x: 78, y: 74, width: 84, height: 84))
    drawText("HeWillCook", at: CGPoint(x: 184, y: 84), font: displayFont(size: 32, weight: .bold), color: nsColor(0xF1F3F5), in: ctx, tracking: -0.7)
    drawText("WILL COOK  /  COOKOS", at: CGPoint(x: 185, y: 126), font: monoFont(size: 16, weight: .medium), color: nsColor(0x9BB4CE), in: ctx, tracking: 1.2)

    drawText("Building small, dependable systems\nand writing down what holds up.", at: CGPoint(x: 78, y: 214), font: displayFont(size: 52, weight: .bold), color: nsColor(0xF1F3F5), in: ctx, maxWidth: 860, tracking: -1.4)
    drawText("Essays on software craft, local-first tools, and owning your own compute.", at: CGPoint(x: 78, y: 372), font: displayFont(size: 24, weight: .regular), color: nsColor(0x8D97A6), in: ctx, maxWidth: 920)

    ctx.setFillColor(cgColor(0x2D343E))
    ctx.fill(CGRect(x: 78, y: 496, width: 1044, height: 1.5))

    fillRounded(ctx, rect: CGRect(x: 78, y: 534, width: 56, height: 7), radius: 2, color: cgColor(0xE84438))
    fillRounded(ctx, rect: CGRect(x: 142, y: 534, width: 18, height: 7), radius: 2, color: cgColor(0x4F8DFF))
    drawText("hewillcook.com", at: CGPoint(x: 182, y: 523), font: monoFont(size: 24, weight: .semibold), color: nsColor(0x68C7E8), in: ctx)
    drawText("will@hewillcook.com", at: CGPoint(x: 848, y: 523), font: monoFont(size: 22, weight: .medium), color: nsColor(0x9BB4CE), in: ctx)
    _ = try writePNG(ctx, name: "og-default-1200x630.png")
}

// 7. 4K macOS Desktop Wallpaper (3840x2160) -> counter/Stepped-Steel.png
do {
    let w = 3840, h = 2160
    let ctx = makeContext(width: w, height: h)
    drawTerraceBackground(ctx, width: CGFloat(w), height: CGFloat(h), includeStripe: false)
    let data = pngData(from: ctx)
    let wpURL = URL(fileURLWithPath: rootDir).appendingPathComponent("counter/Stepped-Steel.png")
    try data.write(to: wpURL)
    print("  wrote counter/Stepped-Steel.png (\(data.count) bytes)")
}

print("Done exporting brand kit.")
