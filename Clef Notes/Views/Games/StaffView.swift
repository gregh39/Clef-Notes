import CoreText
import SwiftUI

/// A note on a staff, drawn in code.
struct StaffView: View {
    let note: StaffNote
    /// Green once it's been named.
    var isAnswered = false
    /// The note that was picked by mistake, drawn beside the right one.
    var mistake: StaffNote?

    var body: some View {
        Canvas { context, size in
            // Room for ledger lines on both sides of the staff.
            let space = min(size.height / 11, size.width / 10.5)
            let bottom = size.height / 2 + space * 1.9
            let y = { (position: Int) in bottom - Double(position) * space / 2 }
            let pen = NeighborsPen(context: context)

            for line in 0..<5 {
                pen.line([p(space * 0.4, y(line * 2)), p(size.width - space * 0.4, y(line * 2))], .ink, width: 1.3, 0.75)
            }
            context.fill(Self.clef(note.clef, space: space, bottom: bottom), with: .color(Tint.ink.color))

            let noteX = space * 6
            draw(note, at: noteX, y, space, isAnswered ? Tint(0x1F9D55) : .ink, pen)
            if let mistake { draw(mistake, at: noteX + space * 2.8, y, space, Tint(0xE8860C), pen) }
        }
        .background(Tint(0xFFFBF0).color)
        .accessibilityElement()
        .accessibilityLabel("\(note.clef.title) clef. A note \(note.spokenPlace).")
    }

    private func draw(_ note: StaffNote, at x: Double, _ y: (Int) -> Double, _ space: Double, _ tint: Tint, _ pen: NeighborsPen) {
        let ledgers = note.position < 0 ? Array(stride(from: -2, through: note.position, by: -2))
            : Array(stride(from: 10, through: note.position, by: 2))
        for ledger in ledgers {
            pen.line([p(x - space, y(ledger)), p(x + space, y(ledger))], .ink, width: 1.3, 0.75)
        }
        let center = y(note.position)
        pen.at(x, center, degrees: -20).oval(0, 0, space * 0.66, space * 0.47, tint)
        // Stems point toward the middle of the staff.
        let isUp = note.position < 4, side = isUp ? 1.0 : -1.0
        pen.line([p(x + side * space * 0.58, center - side * space * 0.12),
                  p(x + side * space * 0.58, center - side * space * 3.4)], tint, width: space * 0.13)
    }

    /// The symbol from Apple Symbols, scaled so it sits on its line.
    private static func clef(_ clef: Clef, space: Double, bottom: Double) -> Path {
        // In staff spaces: how far the bottom is above the bottom line, and the height.
        let (symbol, base, height) = switch clef {
        case .treble: ("\u{1D11E}", -1.5, 7.0)
        case .alto: ("\u{1D121}", 0.0, 4.0)
        case .bass: ("\u{1D122}", 0.85, 3.2)
        }
        let font = CTFontCreateWithName("AppleSymbols" as CFString, 100, nil)
        var glyphs = [CGGlyph](repeating: 0, count: 2)
        guard CTFontGetGlyphsForCharacters(font, Array(symbol.utf16), &glyphs, 2),
              let outline = CTFontCreatePathForGlyph(font, glyphs[0], nil) else { return Path() }
        let box = outline.boundingBoxOfPath, scale = height * space / box.height
        return Path(outline).applying(
            CGAffineTransform(translationX: space * 0.8, y: bottom - base * space)
                .scaledBy(x: scale, y: -scale)
                .translatedBy(x: -box.minX, y: -box.minY)
        )
    }
}
