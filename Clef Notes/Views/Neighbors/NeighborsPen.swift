import SwiftUI

/// Small drawing helpers for the Neighbors artwork. Everything is drawn in code, so it stays
/// sharp at any size and needs no image assets.
///
/// Each character is drawn around its own origin: feet at (0, 0), with negative y going up.
struct NeighborsPen {
    var context: GraphicsContext

    // MARK: Moving the pen

    func at(_ x: Double, _ y: Double, scale: Double = 1, degrees: Double = 0) -> NeighborsPen {
        var copy = self
        copy.context.translateBy(x: x, y: y)
        if degrees != 0 { copy.context.rotate(by: .degrees(degrees)) }
        if scale != 1 { copy.context.scaleBy(x: scale, y: scale) }
        return copy
    }

    /// Rotates around a point, for heads, tails and swaying bodies.
    func turned(_ degrees: Double, around x: Double, _ y: Double) -> NeighborsPen {
        at(x, y, degrees: degrees).at(-x, -y)
    }

    func faded(_ opacity: Double) -> NeighborsPen {
        var copy = self
        copy.context.opacity *= max(0, min(1, opacity))
        return copy
    }

    func clipped(to rect: CGRect) -> NeighborsPen {
        var copy = self
        copy.context.clip(to: Path(rect))
        return copy
    }

    // MARK: Shapes

    func fill(_ path: Path, _ tint: Tint, _ opacity: Double = 1) {
        context.fill(path, with: .color(tint.color.opacity(opacity)))
    }

    /// An ellipse given by its center and radii.
    func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ tint: Tint, _ opacity: Double = 1) {
        fill(Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2)), tint, opacity)
    }

    /// A rounded rectangle given by its edges.
    func box(_ left: Double, _ top: Double, _ right: Double, _ bottom: Double,
             _ tint: Tint, radius: Double = 0, _ opacity: Double = 1) {
        let rect = CGRect(x: left, y: top, width: right - left, height: bottom - top)
        fill(Path(roundedRect: rect, cornerRadius: radius), tint, opacity)
    }

    func shape(_ points: [CGPoint], _ tint: Tint, _ opacity: Double = 1) {
        fill(Path { $0.addLines(points); $0.closeSubpath() }, tint, opacity)
    }

    func line(_ points: [CGPoint], _ tint: Tint, width: Double, _ opacity: Double = 1) {
        context.stroke(Path { $0.addLines(points) }, with: .color(tint.color.opacity(opacity)),
                       style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    /// A curved line. Used for limbs, smiles, tails and eyebrows.
    func curve(_ start: CGPoint, _ bend: CGPoint, _ end: CGPoint, _ tint: Tint, width: Double, _ opacity: Double = 1) {
        let path = Path { $0.move(to: start); $0.addQuadCurve(to: end, control: bend) }
        context.stroke(path, with: .color(tint.color.opacity(opacity)),
                       style: StrokeStyle(lineWidth: width, lineCap: .round))
    }

    func text(_ string: String, _ x: Double, _ y: Double, size: Double, _ tint: Tint,
              weight: Font.Weight = .bold, design: Font.Design = .rounded) {
        context.draw(Text(string).font(.system(size: size, weight: weight, design: design)).foregroundColor(tint.color),
                     at: CGPoint(x: x, y: y))
    }

    /// A soft circle of light.
    func glow(_ x: Double, _ y: Double, _ radius: Double, _ tint: Tint, _ opacity: Double) {
        let circle = Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
        context.fill(circle, with: .radialGradient(
            Gradient(colors: [tint.color.opacity(opacity), tint.color.opacity(0)]),
            center: CGPoint(x: x, y: y), startRadius: 0, endRadius: radius))
    }

    /// An eye that blinks now and then. `closed` holds it shut in a contented curve.
    func eye(_ x: Double, _ y: Double, size: Double = 1.9, t: Double, seed: Double, closed: Double = 0, tint: Tint = .ink) {
        if closed > 0.5 {
            curve(p(x - size * 1.5, y), p(x, y - size * 1.9), p(x + size * 1.5, y), tint, width: size * 0.8)
        } else {
            let blinking = (t + seed).truncatingRemainder(dividingBy: 3.7) < 0.13
            oval(x, y, size, blinking ? size * 0.2 : size * 1.15, tint)
            if !blinking { oval(x + size * 0.35, y - size * 0.45, size * 0.32, size * 0.32, .white) }
        }
    }
}

func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

func mix(_ a: Double, _ b: Double, _ amount: Double) -> Double { a + (b - a) * amount }

func mix(_ a: CGPoint, _ b: CGPoint, _ amount: Double) -> CGPoint {
    p(mix(a.x, b.x, amount), mix(a.y, b.y, amount))
}

/// A color that can be blended, so the sky can change gradually.
struct Tint {
    let red, green, blue: Double

    init(_ hex: Int) {
        red = Double((hex >> 16) & 0xFF) / 255
        green = Double((hex >> 8) & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
    }

    init(red: Double, green: Double, blue: Double) {
        (self.red, self.green, self.blue) = (red, green, blue)
    }

    var color: Color { Color(red: red, green: green, blue: blue) }

    func blended(with other: Tint, _ amount: Double) -> Tint {
        Tint(red: mix(red, other.red, amount), green: mix(green, other.green, amount), blue: mix(blue, other.blue, amount))
    }

    static let ink = Tint(0x2B2333)
    static let white = Tint(0xFFFFFF)
    static let blush = Tint(0xF0716B)
}

/// Eases a value from one state to the next as time passes.
struct Eased {
    private(set) var from: Double
    private(set) var target: Double
    private var start = Date.distantPast
    let duration: Double

    init(_ value: Double, duration: Double) {
        (from, target, self.duration) = (value, value, duration)
    }

    func value(at date: Date) -> Double {
        let progress = max(0, min(1, date.timeIntervalSince(start) / duration))
        return mix(from, target, progress * progress * (3 - 2 * progress))
    }

    mutating func move(to newTarget: Double, at date: Date = .now) {
        guard newTarget != target else { return }
        from = value(at: date)
        target = newTarget
        start = date
    }
}
