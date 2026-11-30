import AppKit

let arguments = CommandLine.arguments
guard arguments.count == 2 else {
    FileHandle.standardError.write("usage: bar_images <assets_dir>\n".data(using: .utf8)!)
    exit(2)
}
let output = arguments[1]

func bitmap(_ width: Int, _ height: Int) -> NSBitmapImageRep {
    NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
                     bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                     isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
}

func write(_ rep: NSBitmapImageRep, _ name: String) throws {
    try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output + "/" + name))
}

// The outer bar ends follow the screen corner; r rounds the inner corners, 0 leaves them square.
func cornerShape(_ c: CGContext, width w: CGFloat, radius r: CGFloat) {
    c.setFillColor(CGColor(srgbRed: 26/255, green: 20/255, blue: 22/255, alpha: 1))
    c.move(to: CGPoint(x: 8, y: 0))
    c.addLine(to: CGPoint(x: w - r, y: 0))
    if r > 0 { c.addArc(tangent1End: CGPoint(x: w, y: 0), tangent2End: CGPoint(x: w, y: r), radius: r) }
    c.addLine(to: CGPoint(x: w, y: 32 - r))
    if r > 0 { c.addArc(tangent1End: CGPoint(x: w, y: 32), tangent2End: CGPoint(x: w - r, y: 32), radius: r) }
    c.addLine(to: CGPoint(x: 20, y: 32))
    c.addCurve(to: CGPoint(x: 0, y: 12), control1: CGPoint(x: 8.954, y: 32), control2: CGPoint(x: 0, y: 23.046))
    c.addLine(to: CGPoint(x: 0, y: 8))
    c.addCurve(to: CGPoint(x: 8, y: 0), control1: CGPoint(x: 0, y: 3.582), control2: CGPoint(x: 3.582, y: 0))
    c.closePath(); c.fillPath()
}

// Right end of the bar: a curve piece that overlaps the clock island by 12pt.
let edge = bitmap(48, 64)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: edge)
var c = NSGraphicsContext.current!.cgContext
c.scaleBy(x: 2, y: 2)
c.translateBy(x: 24, y: 0); c.scaleBy(x: -1, y: 1)
cornerShape(c, width: 24, radius: 0)
NSGraphicsContext.restoreGraphicsState()
try write(edge, "edge-right.png")

// Left end of the bar: the Menus button, with an SF Symbol in the bar's icon colour.
let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
    .applying(NSImage.SymbolConfiguration(paletteColors: [NSColor(srgbRed: 243/255, green: 217/255, blue: 207/255, alpha: 1)]))
let symbol = NSImage(systemSymbolName: "line.3.horizontal", accessibilityDescription: nil)!.withSymbolConfiguration(config)!
let menus = bitmap(64, 64)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: menus)
c = NSGraphicsContext.current!.cgContext
c.scaleBy(x: 2, y: 2)
cornerShape(c, width: 32, radius: 9)
symbol.draw(in: NSRect(x: 16 - symbol.size.width / 2, y: 16 - symbol.size.height / 2,
                       width: symbol.size.width, height: symbol.size.height))
NSGraphicsContext.restoreGraphicsState()
try write(menus, "menus.png")
