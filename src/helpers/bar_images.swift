import AppKit

let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    FileHandle.standardError.write("usage: bar_images <assets_dir> <labels.json>\n".data(using: .utf8)!)
    exit(2)
}
let output = arguments[1]
let labels = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: URL(fileURLWithPath: arguments[2])))

func bitmap(_ width: Int, _ height: Int) -> NSBitmapImageRep {
    NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
                     bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                     isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
}

func write(_ rep: NSBitmapImageRep, _ name: String) throws {
    try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output + "/" + name))
}

// SketchyBar sizes text as glyph-path width + 1.5, truncated; SF Pro is the system font.
func textWidth(_ text: String, _ weight: NSFont.Weight, _ size: CGFloat) -> Int {
    let string = NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight)])
    return Int(CTLineGetBoundsWithOptions(CTLineCreateWithAttributedString(string), .useGlyphPathBounds).width + 1.5)
}

for side in ["left", "right"] {
    let rep = bitmap(48, 64)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let c = NSGraphicsContext.current!.cgContext
    c.scaleBy(x: 2, y: 2)
    if side == "right" { c.translateBy(x: 24, y: 0); c.scaleBy(x: -1, y: 1) }
    c.setFillColor(CGColor(red: 17/255, green: 19/255, blue: 21/255, alpha: 1))
    c.move(to: CGPoint(x: 8, y: 0))
    c.addLine(to: CGPoint(x: 24, y: 0))
    c.addLine(to: CGPoint(x: 24, y: 32))
    c.addLine(to: CGPoint(x: 20, y: 32))
    c.addCurve(to: CGPoint(x: 0, y: 12), control1: CGPoint(x: 8.954, y: 32), control2: CGPoint(x: 0, y: 23.046))
    c.addLine(to: CGPoint(x: 0, y: 8))
    c.addCurve(to: CGPoint(x: 8, y: 0), control1: CGPoint(x: 0, y: 3.582), control2: CGPoint(x: 3.582, y: 0))
    c.closePath(); c.fillPath()
    NSGraphicsContext.restoreGraphicsState()
    try write(rep, "edge-" + side + ".png")
}

// Solid highlights have transparent cutouts, so no wrapper-colored patch can escape.
for (key, label) in labels {
    // Item width: icon.padding_left 10 + icon + label.padding_left 6 + label + label.padding_right 22.
    let width = 10 + textWidth(key, .semibold, 11) + 6 + textWidth(label, .medium, 12) + 22
    let w = CGFloat(width)
    for (state, rgb) in [("active", [184.0, 208.0, 187.0]), ("dim", [53.0, 70.0, 61.0])] {
        let rep = bitmap(width * 2, 48)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let c = NSGraphicsContext.current!.cgContext
        c.scaleBy(x: 2, y: 2)
        c.setFillColor(CGColor(red: rgb[0]/255, green: rgb[1]/255, blue: rgb[2]/255, alpha: 1))
        c.move(to: CGPoint(x: 16, y: 24)); c.addLine(to: CGPoint(x: w-5, y: 24))
        c.addCurve(to: CGPoint(x: w, y: 19), control1: CGPoint(x: w-2.239, y: 24), control2: CGPoint(x: w, y: 21.761))
        c.addLine(to: CGPoint(x: w, y: 5))
        c.addCurve(to: CGPoint(x: w-5, y: 0), control1: CGPoint(x: w, y: 2.239), control2: CGPoint(x: w-2.239, y: 0))
        c.addLine(to: CGPoint(x: 4, y: 0))
        c.addCurve(to: CGPoint(x: 0, y: 4), control1: CGPoint(x: 1.791, y: 0), control2: CGPoint(x: 0, y: 1.791))
        c.addLine(to: CGPoint(x: 0, y: 8))
        c.addCurve(to: CGPoint(x: 16, y: 24), control1: CGPoint(x: 0, y: 16.837), control2: CGPoint(x: 7.163, y: 24))
        c.closePath(); c.fillPath()
        NSGraphicsContext.restoreGraphicsState()
        try write(rep, "workspace-first-" + key + "-" + state + ".png")
    }
}
