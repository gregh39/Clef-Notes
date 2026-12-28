import SwiftUI

/// What the characters react to in a single frame.
struct NeighborsMood {
    /// Seconds since the scene appeared.
    var t: Double = 0
    /// 0 when it's quiet, 1 when someone is practicing.
    var music: Double = 0
    /// 0 to 1. Rises once the music has gone on for a while, and gives Mr. Pruitt away.
    var charmed: Double = 0
    /// 0 is day, 0.5 is sunset, 1 is night.
    var night: Double = 0

    /// Position in the music, at 100 beats per minute.
    var beat: Double { t * 100 / 60 }

    /// Swings between -1 and 1, once every two beats.
    var sway: Double { sin(beat * .pi) }

    /// Bounces from 0 to 1 on every beat.
    var bounce: Double { abs(sin(beat * .pi)) }
}

extension Neighbor {
    /// Draws the neighbor with their feet at the pen's origin. `portrait` leaves out furniture.
    func draw(_ pen: NeighborsPen, _ mood: NeighborsMood, portrait: Bool = false) {
        switch self {
        case .pruitt: Self.drawPruitt(pen, mood)
        case .okafor: Self.drawOkafor(pen, mood, portrait: portrait)
        case .bea: Self.drawBea(pen, mood, portrait: portrait)
        case .mice: Self.drawMice(pen, mood)
        case .gus: Self.drawGus(pen, mood, portrait: portrait)
        case .lupe: Self.drawLupe(pen, mood)
        }
    }
}

// MARK: - Mrs. Okafor and Biscuit, 3B

extension Neighbor {
    private static func drawOkafor(_ pen: NeighborsPen, _ mood: NeighborsMood, portrait: Bool) {
        let skin = Tint(0x8A5638), skinShade = Tint(0x744429)
        let dress = Tint(0x1F8A8C), dressShade = Tint(0x176E73), gold = Tint(0xF6BE4B)
        let wrap = Tint(0xD63F7C), wrapShade = Tint(0xAD2C62)
        let chair = Tint(0xE08E45), chairShade = Tint(0xC47433)

        if !portrait {
            pen.oval(0, 0, 42, 4, .ink, 0.16)
            pen.box(-27, -8, -21, 1, Tint(0x6B4429), radius: 2)
            pen.box(21, -8, 27, 1, Tint(0x6B4429), radius: 2)
            pen.box(-31, -74, 31, -6, chairShade, radius: 20)
            pen.box(-27, -70, 27, -10, chair, radius: 17)
        }

        // Skirt, legs and slippers.
        if !portrait {
            pen.line([p(-7, -10), p(-8, -2)], skin, width: 5)
            pen.line([p(7, -10), p(8, -2)], skin, width: 5)
            pen.oval(-9, -1, 7, 3.6, wrap)
            pen.oval(9, -1, 7, 3.6, wrap)
        }
        pen.box(-20, -34, 20, -7, dressShade, radius: 10)
        pen.box(-20, -36, 20, -11, dress, radius: 10)

        let upper = pen.turned(mood.sway * 6 * mood.music + sin(mood.t * 1.1) * 0.8, around: 0, -28)

        // Body.
        upper.box(-17, -56, 17, -26, dress, radius: 12)
        for (x, y) in [(-9.0, -36.0), (3, -34), (10, -41), (-3, -43)] { upper.oval(x, y, 1.8, 1.8, gold) }
        for (x, y) in [(-12.0, -18.0), (0, -15), (12, -18), (-6, -23), (7, -22)] { pen.oval(x, y, 1.8, 1.8, gold) }
        upper.box(-5, -58, 5, -48, skinShade, radius: 5)
        upper.curve(p(-9, -52), p(0, -42), p(9, -52), gold, width: 2.6)

        // Head, earrings and headwrap.
        let head = upper.turned(mood.sway * 5 * mood.music, around: 0, -52)
        head.oval(-15, -63, 3, 4, skinShade)
        head.oval(15, -63, 3, 4, skinShade)
        head.oval(-15.5, -57, 2.2, 2.2, gold)
        head.oval(15.5, -57, 2.2, 2.2, gold)
        head.oval(0, -64, 15, 14.5, skin)
        head.fill(Path { path in      // the knot fanning out behind
            path.move(to: p(4, -76))
            path.addCurve(to: p(27, -92), control1: p(6, -96), control2: p(20, -102))
            path.addCurve(to: p(12, -72), control1: p(30, -80), control2: p(22, -74))
        }, wrapShade)
        head.fill(Path { path in
            path.move(to: p(-16.5, -68))
            path.addCurve(to: p(2, -96), control1: p(-23, -86), control2: p(-13, -98))
            path.addCurve(to: p(16.5, -68), control1: p(18, -95), control2: p(23, -83))
            path.addQuadCurve(to: p(-16.5, -68), control: p(0, -80))
        }, wrap)
        head.curve(p(-15, -76), p(0, -92), p(17, -80), gold, width: 2)
        head.curve(p(-12, -84), p(2, -97), p(14, -88), wrapShade, width: 1.6)

        // Face.
        let happy = mood.music
        head.oval(-9, -57.5, 3.2, 2, .blush, 0.45)
        head.oval(9, -57.5, 3.2, 2, .blush, 0.45)
        head.eye(-6, -63.5, t: mood.t, seed: 0.4, closed: happy)
        head.eye(6, -63.5, t: mood.t, seed: 0.4, closed: happy)
        for x in [-6.0, 6.0] {
            head.context.stroke(Path(ellipseIn: CGRect(x: x - 4.8, y: -68.4, width: 9.6, height: 9.6)),
                                with: .color(gold.color), lineWidth: 1.2)
        }
        head.line([p(-1.4, -64), p(1.4, -64)], gold, width: 1.2)
        head.oval(0, -59.5, 2.3, 1.7, skinShade)
        head.curve(p(-4.5, -55), p(0, -51.5 + happy * 1.2), p(4.5, -55), Tint(0x4A2418), width: 1.6)

        // Tea in one hand. She takes a sip every few seconds, but never while listening.
        let sipClock = mood.t.truncatingRemainder(dividingBy: 7)
        let sip = (sipClock < 2 ? sin(sipClock / 2 * .pi) : 0) * (1 - mood.music)
        let cup = mix(p(-11, -35), p(-5, -51), sip)
        upper.curve(p(-14, -49), p(-27, -38), p(cup.x - 2, cup.y + 1), dressShade, width: 7)
        upper.box(cup.x - 4, cup.y - 5, cup.x + 5, cup.y + 3, .white, radius: 2.5)
        upper.box(cup.x - 4, cup.y - 2.4, cup.x + 5, cup.y - 1, wrap)
        upper.oval(cup.x - 4, cup.y + 1, 3.4, 3.4, skin)
        for index in 0..<2 {
            let rise = (mood.t * 0.5 + Double(index) * 0.5).truncatingRemainder(dividingBy: 1)
            upper.oval(cup.x + sin(rise * 6 + Double(index)) * 1.6, cup.y - 8 - rise * 9, 1.3, 2, .white, (1 - rise) * 0.6)
        }

        // The other hand conducts.
        let conducting = p(28 + mood.sway * 6, -64 + cos(mood.beat * 2 * .pi) * 5)
        let hand = mix(p(13, -33), conducting, mood.music)
        upper.curve(p(14, -49), mix(p(26, -40), p(28, -45), mood.music), hand, dressShade, width: 7)
        upper.oval(hand.x, hand.y, 3.6, 3.6, skin)

        if !portrait {
            // Chair arms sit in front of her.
            pen.box(-37, -34, -24, -5, chairShade, radius: 6)
            pen.box(24, -34, 37, -5, chairShade, radius: 6)
            pen.box(-37, -36, -24, -24, chair, radius: 6)
            pen.box(24, -36, 37, -24, chair, radius: 6)
        }
    }

    static func drawCat(_ pen: NeighborsPen, _ mood: NeighborsMood) {
        let fur = Tint(0xF3A04E), stripe = Tint(0xD67E2E), cream = Tint(0xFFE9CC)
        let swish = sin(mood.t * mix(1.3, 5.2, mood.music)) * mix(5, 9, mood.music)

        pen.oval(0, 0, 15, 2.6, .ink, 0.16)
        pen.curve(p(9, -4), p(23, -4), p(19 + swish * 0.6, -21 - abs(swish) * 0.4), fur, width: 5)
        pen.oval(19 + swish * 0.6, -21 - abs(swish) * 0.4, 2.8, 2.8, cream)
        pen.oval(0, -10, 11, 11.5, fur)
        pen.oval(0, -7.5, 6.5, 8, cream)
        pen.oval(-4.5, -1.5, 4, 2.6, cream)
        pen.oval(4.5, -1.5, 4, 2.6, cream)

        let head = pen.at(0, mood.bounce * -2 * mood.music).turned(mood.sway * 9 * mood.music, around: 0, -16)
        let twitch = mood.t.truncatingRemainder(dividingBy: 4.3) < 0.18 ? 2.5 : 0
        head.shape([p(-10, -24), p(-9 - twitch, -35), p(-1.5, -29)], fur)
        head.shape([p(10, -24), p(9, -35), p(1.5, -29)], fur)
        head.shape([p(-8, -26), p(-7.8 - twitch, -31.5), p(-4, -28)], .blush, 0.6)
        head.shape([p(8, -26), p(7.8, -31.5), p(4, -28)], .blush, 0.6)
        head.oval(0, -22, 11.5, 9.5, fur)
        for x in [-3.0, 0, 3] { head.line([p(x, -30), p(x, -27.5)], stripe, width: 1.5) }
        head.oval(0, -18.5, 5.5, 4, cream)
        head.eye(-5, -23, size: 1.6, t: mood.t, seed: 1.9, closed: mood.music)
        head.eye(5, -23, size: 1.6, t: mood.t, seed: 1.9, closed: mood.music)
        head.shape([p(-1.6, -20.6), p(1.6, -20.6), p(0, -19)], .blush)
        head.curve(p(-2.8, -18), p(-1.4, -16.2), p(0, -18.2), .ink, width: 0.9)
        head.curve(p(2.8, -18), p(1.4, -16.2), p(0, -18.2), .ink, width: 0.9)
        for side in [-1.0, 1.0] {
            head.line([p(side * 7, -19.5), p(side * 14, -20.5)], cream, width: 0.7)
            head.line([p(side * 7, -18), p(side * 13.5, -17)], cream, width: 0.7)
        }
    }
}

// MARK: - Mr. Pruitt, 4A

extension Neighbor {
    private static func drawPruitt(_ pen: NeighborsPen, _ mood: NeighborsMood) {
        let skin = Tint(0xF2C6A6), skinShade = Tint(0xDFA585)
        let cardigan = Tint(0x8C3B4A), cardiganShade = Tint(0x702C3A)
        let trousers = Tint(0x55586B), hair = Tint(0xF1EFF3)
        let grumpiness = mood.music * (1 - mood.charmed)

        // Legs. One slipper starts tapping when he thinks nobody is looking.
        pen.oval(0, 0, 21, 3.4, .ink, 0.18)
        pen.line([p(-6, -36), p(-7, -4)], trousers, width: 8)
        pen.line([p(6, -36), p(7, -4)], trousers, width: 8)
        pen.box(-16, -5.5, -2, 1, Tint(0x3F6E5B), radius: 3.2)
        pen.turned(-24 * mood.bounce * mood.charmed, around: 3, 0).box(2, -5.5, 17, 1, Tint(0x3F6E5B), radius: 3.2)

        let upper = pen.turned(mood.sway * 1.6 * mood.charmed + sin(mood.t * 0.9) * 0.5, around: 0, -34)
        upper.box(-15, -69, 15, -31, cardiganShade, radius: 9)
        upper.box(-15, -69, 15, -34, cardigan, radius: 9)
        upper.shape([p(-7, -69), p(7, -69), p(0, -49)], .white)
        for y in [-44.0, -38] { upper.oval(0, y, 1.3, 1.3, Tint(0xF6BE4B)) }

        // Head sinks into his shoulders when the music starts.
        let head = upper.at(0, grumpiness * 2.5).turned(mood.sway * 4 * mood.charmed, around: 0, -68)
        head.box(-4.5, -73, 4.5, -64, skinShade, radius: 4)
        head.oval(-13, -82, 3.4, 4.6, skinShade)
        head.oval(13, -82, 3.4, 4.6, skinShade)
        head.oval(0, -83, 13, 16, skin)
        for side in [-1.0, 1.0] {
            head.oval(side * 13, -89, 4.2, 4.6, hair)
            head.oval(side * 14.5, -85, 3.2, 3.8, hair)
        }
        head.curve(p(-2, -98), p(1, -104), p(6, -100), hair, width: 1.5)

        // Eyes under a formidable pair of eyebrows.
        head.eye(-5, -83, size: 1.7, t: mood.t, seed: 2.6, closed: mood.music)
        head.eye(5, -83, size: 1.7, t: mood.t, seed: 2.6, closed: mood.music)
        let browInner = -87.0 + grumpiness * 2.4 - mood.charmed * 3
        let browOuter = -89.0 - grumpiness * 1.5 + mood.charmed * 0.5
        head.line([p(-10, browOuter), p(-2.4, browInner)], hair, width: 3.8)
        head.line([p(10, browOuter), p(2.4, browInner)], hair, width: 3.8)
        head.oval(0, -78, 3.6, 4.6, skinShade)

        // Mouth hides beneath the mustache, so a smile shows in his cheeks.
        head.oval(-9, -76, 3, 2, .blush, 0.25 + mood.charmed * 0.4)
        head.oval(9, -76, 3, 2, .blush, 0.25 + mood.charmed * 0.4)
        head.curve(p(-4, -70.5), p(0, -72.5 + mood.charmed * 5), p(4, -70.5), Tint(0x8A4B3C), width: 1.5)
        let whiskers = mix(-70.5, -74.5, mood.charmed)
        head.curve(p(-9, whiskers), p(-4, -76.5), p(0, -73.8), hair, width: 4.2)
        head.curve(p(9, whiskers), p(4, -76.5), p(0, -73.8), hair, width: 4.2)

        // Bow tie.
        let tie = Tint(0xF6BE4B)
        upper.shape([p(0, -65.5), p(-7, -69), p(-7, -62)], tie)
        upper.shape([p(0, -65.5), p(7, -69), p(7, -62)], tie)
        upper.oval(0, -65.5, 1.9, 1.9, Tint(0xD9983A))

        // The newspaper drops as his hands fly to his ears.
        let paper = upper.at(0, mood.music * 26).faded(1 - mood.music * 1.6)
        paper.box(-20, -61, 20, -36, Tint(0xE4DECF), radius: 1)
        paper.box(-20, -61, -0.4, -36, Tint(0xF7F2E6), radius: 1)
        paper.text("THE DAILY SIGH", -9.6, -57.6, size: 1.7, .ink, weight: .black, design: .serif)
        paper.box(-17.5, -54, -10, -46, Tint(0xB9B4A8))
        for row in 0..<6 {
            let y = -53.5 + Double(row) * 2.7
            if row < 3 { paper.line([p(-8, y), p(-3, y)], Tint(0xB9B4A8), width: 0.8) }
            else { paper.line([p(-17, y), p(-3, y)], Tint(0xB9B4A8), width: 0.8) }
            paper.line([p(3, y - 3), p(17, y - 3)], Tint(0xC6C0B2), width: 0.8)
        }
        for side in [-1.0, 1.0] {
            let hand = mix(p(side * 19, -46), p(side * 15, -80 + grumpiness * 2.5), mood.music)
            let elbow = mix(p(side * 26, -48), p(side * 36, -64), mood.music)
            upper.curve(p(side * 13, -62), elbow, hand, cardiganShade, width: 7)
            upper.oval(hand.x, hand.y, 4, 4.4, skin)
        }
    }
}

// MARK: - Bea, 2B

extension Neighbor {
    private static func drawBea(_ pen: NeighborsPen, _ mood: NeighborsMood, portrait: Bool) {
        let skin = Tint(0xFAD3AE), hair = Tint(0x2E2536), overalls = Tint(0xFFC83D), overallsShade = Tint(0xE8A820)
        let shirt = Tint(0xFFFFFF), stripe = Tint(0xEF5B5B)

        // Idle, she can't stand still: a little hop every few seconds.
        let hopClock = mood.t.truncatingRemainder(dividingBy: 3.4)
        let hop = (hopClock < 0.45 ? sin(hopClock / 0.45 * .pi) * 7 : 0) * (1 - mood.music) + mood.bounce * 2.5 * mood.music
        let body = pen.at(0, -hop)

        pen.oval(0, 0, 18 - hop * 0.4, 3, .ink, 0.16)
        body.line([p(-5.5, -18), p(-5.5, -4)], overallsShade, width: 8)
        body.line([p(5.5, -18), p(5.5, -4)], overallsShade, width: 8)
        body.box(-12, -5, -1, 0.5, stripe, radius: 2.6)
        body.box(1, -5, 12, 0.5, stripe, radius: 2.6)

        body.box(-11.5, -42, 11.5, -20, shirt, radius: 7)
        for y in [-39.0, -34] { body.box(-11.5, y, 11.5, y + 2.2, stripe) }
        body.box(-11.5, -31, 11.5, -14, overalls, radius: 4)
        body.box(-7.5, -37, 7.5, -26, overalls, radius: 2)
        body.line([p(-6.5, -36), p(-7.5, -41)], overalls, width: 2.8)
        body.line([p(6.5, -36), p(7.5, -41)], overalls, width: 2.8)
        body.oval(-6, -35.5, 1.3, 1.3, .white)
        body.oval(6, -35.5, 1.3, 1.3, .white)
        body.box(-4, -31.5, 4, -26.5, overallsShade, radius: 1.4)

        // Head and pigtails, which bounce a moment after she does.
        let head = body.turned(mood.sway * 8 * mood.music + sin(mood.t * 1.6) * 2, around: 0, -42)
        let flop = sin(mood.beat * 2 * .pi - 0.9) * 13 * mood.music + sin(mood.t * 2.2) * 3
        for side in [-1.0, 1.0] {
            let tail = head.turned(side * flop, around: side * 13, -62)
            tail.oval(side * 19, -56, 5.6, 9, hair)
            tail.oval(side * 14.5, -62, 3, 3, stripe)
        }
        head.oval(0, -58, 15.2, 15.5, hair)
        head.oval(0, -55, 13.4, 12.4, skin)
        head.fill(Path { path in      // fringe
            path.move(to: p(-14.2, -55))
            path.addCurve(to: p(14.2, -55), control1: p(-13, -78), control2: p(13, -78))
            path.addQuadCurve(to: p(-14.2, -55), control: p(1, -68))
        }, hair)
        head.eye(-5, -54.5, size: 2, t: mood.t, seed: 3.1)
        head.eye(5, -54.5, size: 2, t: mood.t, seed: 3.1)
        head.oval(-8.6, -49.8, 2.9, 1.9, .blush, 0.5)
        head.oval(8.6, -49.8, 2.9, 1.9, .blush, 0.5)
        head.oval(0, -51.3, 1.3, 0.9, Tint(0xE9AE84))

        // A big grin with a missing tooth.
        let open = mix(3.2, 5.6, mood.music)
        head.fill(Path { path in
            path.move(to: p(-4.6, -49))
            path.addLine(to: p(4.6, -49))
            path.addQuadCurve(to: p(-4.6, -49), control: p(0, -49 + open * 2))
        }, Tint(0x9C3340))
        head.box(-3.4, -49, -0.4, -47.3, .white, radius: 0.4)
        head.box(1.6, -49, 3.4, -47.3, .white, radius: 0.4)

        // Pots go in front of her, so the spoons land on top.
        if !portrait {
            drawPot(pen.at(-23, 0), width: 11, height: 15, Tint(0x7C8CA5))
            drawPot(pen.at(23, 0), width: 13, height: 12, Tint(0xD9694F))
        }
        for side in [-1.0, 1.0] {
            // Each spoon hits on alternate beats: a slow lift and a fast drop.
            let phase = (mood.beat + (side > 0 ? 0.5 : 0)).truncatingRemainder(dividingBy: 1)
            let lift = phase < 0.7 ? sin(phase / 0.7 * .pi / 2) : 1 - (phase - 0.7) / 0.3
            let hand = mix(p(side * 19, -44), p(side * 20, -27 - lift * 13), mood.music)
            let tipDrum = p(side * 25, -16 - lift * 28)
            let tip = mix(p(side * 25, -58 + sin(mood.t * 3 + side) * 2), tipDrum, mood.music)
            body.line([hand, tip], Tint(0xC98F55), width: 2.6)
            body.oval(tip.x, tip.y, 3.6, 4.4, Tint(0xDDA66B))
            body.curve(p(side * 10, -38), p(side * 19, -32), hand, shirt, width: 5.4)
            body.line([mix(p(side * 10, -38), hand, 0.55), mix(p(side * 10, -38), hand, 0.75)], stripe, width: 5.4)
            body.oval(hand.x, hand.y, 3.3, 3.3, skin)

            if !portrait, mood.music > 0.6, phase < 0.22 {
                let burst = phase / 0.22
                for angle in [-55.0, 0, 55] {
                    let direction = p(sin(angle * .pi / 180), -cos(angle * .pi / 180))
                    let center = p(side * 24 + side * 7, -17)
                    let near = 5 + burst * 5, far = 9 + burst * 7
                    pen.line([p(center.x + direction.x * near, center.y + direction.y * near),
                              p(center.x + direction.x * far, center.y + direction.y * far)],
                             Tint(0xFFF3B0), width: 1.8, 1 - burst)
                }
            }
        }
    }

    private static func drawPot(_ pen: NeighborsPen, width: Double, height: Double, _ tint: Tint) {
        let dark = tint.blended(with: .ink, 0.25)
        pen.oval(0, 0, width + 3, 2.6, .ink, 0.16)
        pen.box(-width - 4, -5, width + 4, -2.5, dark, radius: 1.2)
        pen.box(-width, -height, width, 0, tint, radius: 3)
        pen.box(-width - 1.2, -2.6, width + 1.2, 0.4, dark, radius: 1.4)
        pen.box(-width + 2.4, -height + 3, -width + 4.6, -5, .white, radius: 1, 0.4)
    }
}

// MARK: - Gus, 3A

extension Neighbor {
    private static func drawGus(_ pen: NeighborsPen, _ mood: NeighborsMood, portrait: Bool) {
        let skin = Tint(0xE8B48E), skinShade = Tint(0xCF9570), beard = Tint(0xB5562E), beardShade = Tint(0x96421F)
        let shirt = Tint(0x5C8FBF), apron = Tint(0xFFF6E6), apronShade = Tint(0xE9DAC0)

        if !portrait {
            pen.oval(0, 0, 26, 3.6, .ink, 0.16)
            pen.line([p(-9, -24), p(-10, -4)], Tint(0x55586B), width: 11)
            pen.line([p(9, -24), p(10, -4)], Tint(0x55586B), width: 11)
        }

        // He leans into the dough when it's quiet and bounces when there's music.
        let push = max(0, sin(mood.t * 2.4)) * (1 - mood.music)
        let body = pen.at(0, push * 1.5 - mood.bounce * 2 * mood.music).turned(mood.sway * 2.5 * mood.music, around: 0, -20)
        body.oval(0, -40, 25, 25, shirt)
        body.box(-16, -56, 16, -16, apron, radius: 10)
        body.box(-9, -34, 9, -22, apronShade, radius: 3)
        body.line([p(-12, -54), p(-9, -64)], apron, width: 3)
        body.line([p(12, -54), p(9, -64)], apron, width: 3)

        // Head, baker's hat and a beard with flour in it.
        let head = body.turned(mood.sway * 5 * mood.music, around: 0, -62)
        head.oval(-15, -73, 3.2, 4, skinShade)
        head.oval(15, -73, 3.2, 4, skinShade)
        head.oval(0, -74, 15, 14.5, skin)
        head.fill(Path { path in
            path.move(to: p(-15, -75))
            path.addCurve(to: p(15, -75), control1: p(-16, -47), control2: p(16, -47))
            path.addQuadCurve(to: p(-15, -75), control: p(0, -66))
        }, beard)
        head.curve(p(-7, -59.5), p(0, -56), p(7, -59.5), beardShade, width: 1.4)
        for (x, y) in [(-8.0, -64.0), (9, -65), (4, -58.5)] { head.oval(x, y, 1.1, 0.9, .white, 0.8) }
        head.curve(p(-7, -67.5), p(-3, -71), p(0, -69), beardShade, width: 3.6)
        head.curve(p(7, -67.5), p(3, -71), p(0, -69), beardShade, width: 3.6)
        let smile = 1.5 + mood.music * 1.8
        head.curve(p(-3.5, -65.5), p(0, -65.5 + smile), p(3.5, -65.5), Tint(0x5A2414), width: 1.5)
        head.eye(-5.5, -77, size: 1.8, t: mood.t, seed: 1.2, closed: mood.music)
        head.eye(5.5, -77, size: 1.8, t: mood.t, seed: 1.2, closed: mood.music)
        head.oval(0, -73, 3.4, 2.8, Tint(0xE39A78))
        head.oval(-9.5, -72.5, 3, 2, .blush, 0.45)
        head.oval(9.5, -72.5, 3, 2, .blush, 0.45)
        head.line([p(-8, -81.5), p(-3.5, -82.3)], beard, width: 2)
        head.line([p(8, -81.5), p(3.5, -82.3)], beard, width: 2)
        head.box(-13, -91, 13, -83, apronShade, radius: 2)
        for (x, y, radius) in [(-9.0, -94.0, 7.5), (9, -94, 7.5), (0, -97, 9)] { head.oval(x, y, radius, radius * 0.9, .white) }
        head.box(-12.4, -91.5, 12.4, -85, .white, radius: 2)

        if !portrait {
            // His table, ready for the night's baking.
            pen.box(-50, -26, 50, -21, Tint(0xC98F55), radius: 1.5)
            pen.box(-46, -21, -41, 0, Tint(0xA8713D))
            pen.box(41, -21, 46, 0, Tint(0xA8713D))
            for x in [-37.0, 31] {
                pen.oval(x, -30, 9, 5.5, Tint(0xD98B3E))
                for slash in [-3.5, 0, 3.5] { pen.line([p(x + slash - 1, -33), p(x + slash + 1, -29)], Tint(0xF5C98A), width: 1.2) }
            }
        }

        // The dough is tossed once a bar, spinning as it falls.
        let toss = (mood.beat / 2).truncatingRemainder(dividingBy: 1)
        let height = sin(toss * .pi) * 20 * mood.music
        let caught = p(0, -47)
        let dough = mix(p(0, -29), p(0, caught.y - height), mood.music)
        let width = mix(11 + push * 2.5, 13 + sin(toss * .pi) * 5, mood.music)
        for side in [-1.0, 1.0] {
            let hand = mix(p(side * 8, -31 + push * 1.5), p(side * 12, caught.y + 3 - height * 0.15), mood.music)
            body.curve(p(side * 21, -50), p(side * 29, -36), hand, shirt, width: 8.5)
            body.oval(hand.x, hand.y, 4.4, 4.2, skin)
        }
        let spun = pen.turned(sin(mood.beat * .pi) * 9 * mood.music, around: 0, dough.y)
        spun.oval(0, dough.y + 0.8, width, mix(5.5 - push * 1.5, 3.6, mood.music), Tint(0xE6D0A8))
        spun.oval(0, dough.y, width, mix(5 - push * 1.5, 3, mood.music), Tint(0xFBEBCB))
    }
}

// MARK: - Lupe, the super

extension Neighbor {
    private static func drawLupe(_ pen: NeighborsPen, _ mood: NeighborsMood) {
        let skin = Tint(0xC98B62), skinShade = Tint(0xB07449), hair = Tint(0x3A2430)
        let suit = Tint(0x2F6FA8), suitShade = Tint(0x24588A), scarf = Tint(0xF2A33A), broom = Tint(0xD9A566)
        let sweep = sin(mood.t * 2.1) * (1 - mood.music)

        pen.oval(0, 0, 19, 3, .ink, 0.2)
        let step = mood.sway * 3 * mood.music
        pen.line([p(-5.5, -32), p(-6.5 + step, -4)], suitShade, width: 9)
        pen.line([p(5.5, -32), p(6.5 + step, -4)], suitShade, width: 9)
        pen.box(-14 + step, -6, -1.5 + step, 0.5, Tint(0x6B4429), radius: 2.6)
        pen.box(1.5 + step, -6, 14 + step, 0.5, Tint(0x6B4429), radius: 2.6)

        let body = pen.at(step, 0).turned(mood.sway * 6 * mood.music + sweep * 2, around: 0, -30)
        body.box(-14, -62, 14, -28, suit, radius: 8)
        body.box(-14.5, -36, 14.5, -31, Tint(0x7B4B33), radius: 1.5)
        body.box(-12, -35, -6, -25, Tint(0x9A6A48), radius: 1.5)
        body.line([p(-10, -36), p(-10, -41)], Tint(0xBFC6D4), width: 1.8)
        body.line([p(-7.6, -36), p(-7.6, -39)], Tint(0xE2574C), width: 1.8)
        body.box(-3, -35, 3, -32, Tint(0xF6BE4B), radius: 0.8)
        body.line([p(0, -60), p(0, -38)], suitShade, width: 1.2)
        body.box(3, -54, 10, -48, .white, radius: 1)
        body.text("LUPE", 6.5, -51, size: 2.6, .ink, weight: .black)
        body.box(-4.5, -67, 4.5, -58, skinShade, radius: 4)

        let head = body.turned(mood.sway * 5 * mood.music, around: 0, -62)
        for (x, y, radius) in [(-13.0, -76.0, 7.0), (13, -76, 7), (-12, -68, 5.5), (12, -68, 5.5), (-8, -85, 7.5), (8, -85, 7.5), (0, -88, 8)] {
            head.oval(x, y, radius, radius, hair)
        }
        head.oval(0, -74, 13, 13.5, skin)
        head.fill(Path { path in      // headscarf
            path.move(to: p(-13.5, -77))
            path.addQuadCurve(to: p(13.5, -77), control: p(0, -96))
            path.addQuadCurve(to: p(-13.5, -77), control: p(0, -84))
        }, scarf)
        head.oval(13, -79, 2.8, 2.8, scarf)
        head.shape([p(13, -79), p(20, -84), p(19, -77)], scarf)
        head.eye(-5, -73.5, size: 1.8, t: mood.t, seed: 0.9, closed: mood.music)
        head.eye(5, -73.5, size: 1.8, t: mood.t, seed: 0.9, closed: mood.music)
        head.curve(p(-7.5, -77.5), p(-5, -79), p(-2.5, -77.8), hair, width: 1.3)
        head.curve(p(7.5, -77.5), p(5, -79), p(2.5, -77.8), hair, width: 1.3)
        head.oval(0, -70, 2, 1.5, skinShade)
        head.oval(-8.5, -68.5, 2.8, 1.8, .blush, 0.45)
        head.oval(8.5, -68.5, 2.8, 1.8, .blush, 0.45)
        head.curve(p(-4.5, -66.5), p(0, -63.5 + mood.music), p(4.5, -66.5), Tint(0x6B2E22), width: 1.6)

        // The broom sweeps, then becomes a dance partner.
        let tilt = mix(14 + sweep * 9, mood.sway * 13, mood.music)
        let handle = pen.at(step + mix(20, 19, mood.music), mix(0, -mood.bounce * 3, mood.music), degrees: tilt)
        handle.line([p(0, -8), p(0, -70)], broom, width: 2.8)
        handle.shape([p(-4, -13), p(4, -13), p(8.5, 0), p(-8.5, 0)], Tint(0xF3C96B))
        handle.box(-4.5, -15, 4.5, -11.5, Tint(0xE2574C), radius: 1)
        for x in [-4.5, 0, 4.5] { handle.line([p(x * 0.5, -10), p(x, -1.5)], Tint(0xD9A441), width: 0.9) }
        func grip(_ along: Double) -> CGPoint {
            let angle = tilt * .pi / 180
            return p(mix(20, 19, mood.music) + sin(angle) * along, -cos(angle) * along - mood.bounce * 3 * mood.music)
        }
        let high = grip(52), low = grip(38)
        let arms = pen.at(step, 0)
        arms.curve(p(-12, -57), p(-6, -36), low, suitShade, width: 6.6)
        arms.curve(p(12, -57), p(24, -56), high, suitShade, width: 6.6)
        arms.oval(low.x, low.y, 3.6, 3.6, skin)
        arms.oval(high.x, high.y, 3.6, 3.6, skin)
    }
}

// MARK: - Pip, Dot, Crumb and Tiny, 4B

extension Neighbor {
    /// The whole quartet, side by side and about 110 wide, or just Pip and Dot where space is tight.
    static func drawMice(_ pen: NeighborsPen, _ mood: NeighborsMood, onlyTwo: Bool = false) {
        drawMouse(pen.at(onlyTwo ? -14 : -41, 0), mood, .pip)
        drawMouse(pen.at(onlyTwo ? 13 : -14, 0), mood, .dot)
        guard !onlyTwo else { return }
        drawMouse(pen.at(13, 0), mood, .crumb)
        drawMouse(pen.at(44, 0), mood, .tiny)
    }

    /// One mouse without an instrument, for Mouse Choir. `voice` is 1 while singing.
    static func drawSinger(_ pen: NeighborsPen, _ mood: NeighborsMood, _ mouse: ChoirMouse, voice: Double, moves: Bool) {
        drawMouse(pen.at(0, moves ? voice * -3 : 0), mood, mouse, voice: voice)
    }

    /// One mouse, about 42 tall. The one in the scarf plays the cello and the others play violins,
    /// unless they're singing (`voice`).
    private static func drawMouse(_ pen: NeighborsPen, _ mood: NeighborsMood, _ mouse: ChoirMouse, voice: Double? = nil) {
        let pen = pen.at(0, 0, scale: mouse.size), fur = mouse.fur, outfit = mouse.outfit, seed = mouse.seed, wears = mouse.wears
        let shade = fur.blended(with: .ink, 0.16), cream = fur.blended(with: .white, 0.72)
        let pink = Tint(0xF5A6B0), wood = Tint(0xB5652F), woodDark = Tint(0x7E4320)
        let music = mood.music
        // Bows go back and forth together, as they should in a quartet.
        let bowing = sin(mood.beat * .pi) * music

        pen.oval(0, 0, 11, 2, .ink, 0.16)
        let swish = sin(mood.t * mix(1.1, 4, music) + seed) * 3
        pen.curve(p(6, -3), p(15, -1), p(14 + swish, -13), pink, width: 1.7)
        pen.oval(-4, -1.2, 4, 2, pink)
        pen.oval(4, -1.2, 4, 2, pink)

        let body = pen.at(0, mood.bounce * -1.8 * music).turned(mood.sway * 4 * music, around: 0, 0)
        body.oval(0, -10, 8.8, 9.6, fur)
        body.oval(0, -8.5, 5.6, 7.4, cream)

        let head = body.turned(mood.sway * 5 * music + sin(mood.t * 0.8 + seed * 2) * 2, around: 0, -18)
        let twitch = (mood.t + seed * 1.7).truncatingRemainder(dividingBy: 4.1) < 0.2 ? 1.2 : 0
        for side in [-1.0, 1.0] {
            head.oval(side * 8.6, -33 - (side > 0 ? twitch : 0), 6.4, 6.4, shade)
            head.oval(side * 8.6, -32.6 - (side > 0 ? twitch : 0), 4.2, 4.2, pink)
        }
        head.oval(0, -25, 10, 8.6, fur)
        head.oval(0, -21.6, 5.6, 4.2, cream)
        head.oval(-7, -22, 2.1, 1.4, .blush, 0.4)
        head.oval(7, -22, 2.1, 1.4, .blush, 0.4)
        head.eye(-4.3, -26.4, size: 1.6, t: mood.t, seed: seed, closed: voice ?? music)
        head.eye(4.3, -26.4, size: 1.6, t: mood.t, seed: seed, closed: voice ?? music)
        for side in [-1.0, 1.0] {
            head.line([p(side * 5, -22.4), p(side * 12, -23.6)], shade, width: 0.5)
            head.line([p(side * 5, -21.4), p(side * 12, -20.6)], shade, width: 0.5)
        }
        if let voice, voice > 0.1 {
            head.oval(0, -19.4, 2.4, 0.6 + voice * 2.2, Tint(0x6B3A3A))
        } else {
            head.curve(p(-2.4, -20.4), p(0, -18.2 + music * 0.6), p(2.4, -20.4), Tint(0x6B3A3A), width: 0.9)
        }
        head.oval(0, -22.8, 1.6, 1.2, Tint(0xE86F80))

        switch wears {
        case .bowTie:
            body.shape([p(0, -16.4), p(-5, -19), p(-5, -13.8)], outfit)
            body.shape([p(0, -16.4), p(5, -19), p(5, -13.8)], outfit)
            body.oval(0, -16.4, 1.4, 1.4, outfit.blended(with: .ink, 0.25))
        case .bow:
            head.shape([p(6, -36), p(0.5, -39.5), p(0.5, -33)], outfit)
            head.shape([p(6, -36), p(11.5, -39.5), p(11.5, -33)], outfit)
            head.oval(6, -36, 1.6, 1.6, outfit.blended(with: .ink, 0.2))
        case .beret:
            head.oval(-1.5, -33.4, 8, 3.2, outfit)
            head.line([p(-1.5, -36), p(-1, -38)], outfit, width: 1.2)
        case .scarf:
            body.box(-7, -18.4, 7, -14.6, outfit, radius: 1.9)
            body.box(-6.4, -16, -2.6, -8, outfit.blended(with: .ink, 0.1), radius: 1.2)
        }

        if let voice {
            // Arms open wide for the high notes, and the low ones.
            for side in [-1.0, 1.0] {
                let hand = mix(p(side * 7, -7), p(side * 14, -19), voice)
                body.curve(p(side * 6.6, -13), p(side * 11.5, -10), hand, shade, width: 2.8)
                body.oval(hand.x, hand.y, 1.8, 1.8, pink)
            }
        } else if wears == .scarf {
            // The cello stands in front of him.
            let cello = body.turned(8, around: 2, 0)
            cello.line([p(2, 1), p(2, -4)], .ink, width: 0.8)
            cello.line([p(2, -12), p(2, -24)], woodDark, width: 1.7)
            cello.oval(2, -6, 5.2, 4.6, wood)
            cello.oval(2, -11.6, 4.2, 3.8, wood)
            cello.line([p(2, -4), p(2, -14)], cream, width: 0.6)
            let hand = p(-6 + bowing * 3, -8)
            body.line([p(hand.x - 1, hand.y), p(hand.x + 15, hand.y - 1)], woodDark, width: 0.9)
            body.curve(p(-7, -13), p(-11, -9), hand, shade, width: 2.8)
            body.oval(hand.x, hand.y, 1.8, 1.8, pink)
            body.curve(p(7, -13), p(9.5, -17), p(5.4, -18.6), shade, width: 2.8)
            body.oval(5.4, -18.6, 1.8, 1.8, pink)
        } else {
            // A violin, up under the chin for music and resting on the hip otherwise.
            let chin = mix(p(7, -7.5), p(6.5, -15.5), music)
            let violin = body.at(chin.x, chin.y, degrees: mix(62, -8, music))
            violin.line([p(2, 0), p(10, 0)], woodDark, width: 1.3)
            violin.oval(-1.6, 0, 3, 2.8, wood)
            violin.oval(2, 0, 2.5, 2.3, wood)
            violin.line([p(-2, 0), p(4, 0)], cream, width: 0.5)
            let left = mix(p(8, -8.5), p(13, -16), music)
            body.curve(p(6.6, -13), p(11, -10), left, shade, width: 2.8)
            body.oval(left.x, left.y, 1.8, 1.8, pink)
            let hand = mix(p(-8.5, -6), p(1.5 + bowing * 2, -9.5 + bowing * 1.5), music)
            body.line([hand, mix(p(-10, 1), p(hand.x + 8, hand.y - 11), music)], woodDark, width: 0.8)
            body.curve(p(-6.6, -13), p(-10.5, -9), hand, shade, width: 2.8)
            body.oval(hand.x, hand.y, 1.8, 1.8, pink)
        }
    }
}

private enum MouseOutfit { case bowTie, bow, beret, scarf }

extension ChoirMouse {
    var outfit: Tint {
        switch self {
        case .tiny: Tint(0xF2A93B)
        case .pip: Tint(0xE2574C)
        case .dot: Tint(0xD63F7C)
        case .crumb: Tint(0x2F8F8C)
        }
    }

    fileprivate var fur: Tint {
        switch self {
        case .tiny: Tint(0x9A94A8)
        case .pip: Tint(0xB9A9A0)
        case .dot: Tint(0xE9D3B8)
        case .crumb: Tint(0xC98F62)
        }
    }

    fileprivate var size: Double {
        switch self {
        case .tiny: 1.16
        case .pip, .dot: 1
        case .crumb: 0.92
        }
    }

    /// Keeps them from blinking together.
    fileprivate var seed: Double {
        switch self {
        case .tiny: 3.1
        case .pip: 0.3
        case .dot: 1.4
        case .crumb: 2.2
        }
    }

    fileprivate var wears: MouseOutfit {
        switch self {
        case .tiny: .scarf
        case .pip: .bowTie
        case .dot: .bow
        case .crumb: .beret
        }
    }
}
