import SwiftUI

/// Draws the apartment building, cut open like a dollhouse, with its surroundings.
///
/// The building is drawn in its own 390 × 690 space. The sky and pavement stretch to fill
/// whatever is left over.
struct NeighborsBuilding {
    static let size = CGSize(width: 390, height: 690)
    private static let streetLevel = 640.0

    let mood: NeighborsMood
    var residents = Set(Neighbor.allCases)
    var player = PlayerSilhouette.violin

    private static let lupeSpot = p(306, 658)

    /// Where to tap for each neighbor, in the building's own space.
    static func area(of neighbor: Neighbor) -> CGRect {
        neighbor == .lupe ? CGRect(x: lupeSpot.x - 36, y: lupeSpot.y - 96, width: 72, height: 102) : room(neighbor.apartment)
    }

    /// The inside of each apartment, in the building's own space.
    static func room(_ apartment: String) -> CGRect {
        let top: Double = switch apartment.first {
        case "4": 180
        case "3": 300
        default: 420
        }
        return CGRect(x: apartment.hasSuffix("A") ? 35 : 199, y: top, width: 156, height: 112)
    }

    /// How the building fits into the space it's given: centered, standing on the bottom edge.
    static func placement(in size: CGSize) -> (scale: Double, origin: CGPoint) {
        let scale = min(size.width / Self.size.width, size.height / Self.size.height)
        return (scale, CGPoint(x: (size.width - Self.size.width * scale) / 2, y: size.height - Self.size.height * scale))
    }

    func draw(in context: GraphicsContext, size: CGSize) {
        let placement = Self.placement(in: size)
        drawSky(NeighborsPen(context: context), size)
        let street = placement.origin.y + Self.streetLevel * placement.scale
        let screen = NeighborsPen(context: context)
        let pavement = Tint(0xC9C3CF).blended(with: Tint(0x3A3556), mood.night)
        screen.box(0, street, size.width, size.height, pavement)
        screen.box(0, street, size.width, street + 3, pavement.blended(with: .white, 0.25))

        let pen = screen.at(placement.origin.x, placement.origin.y, scale: placement.scale)
        drawRoof(pen)
        drawWalls(pen)
        drawPruittsRoom(inside("4A", pen))
        residents.contains(.mice) ? drawMiceRoom(inside("4B", pen)) : drawEmptyRoom(inside("4B", pen))
        residents.contains(.gus) ? drawGussRoom(inside("3A", pen)) : drawEmptyRoom(inside("3A", pen))
        drawOkaforsRoom(inside("3B", pen))
        drawMusicRoom(inside("2A", pen))
        residents.contains(.bea) ? drawBeasRoom(inside("2B", pen)) : drawEmptyRoom(inside("2B", pen))
        for apartment in ["4A", "4B", "3A", "3B", "2A", "2B"] { drawDoorPlate(apartment, pen) }
        drawLobby(pen)
        if residents.contains(.lupe) { Neighbor.lupe.draw(pen.at(Self.lupeSpot.x, Self.lupeSpot.y), mood) }
        drawFloatingNotes(pen)
    }

    private func inside(_ apartment: String, _ pen: NeighborsPen) -> NeighborsPen {
        let room = Self.room(apartment)
        return pen.clipped(to: room).at(room.minX, room.minY)
    }

    private var rug: Double { 106 }

    // MARK: Outside

    /// Blends day, sunset and night versions of a color.
    private func sky(_ day: Int, _ sunset: Int, _ night: Int) -> Tint {
        mood.night < 0.5
            ? Tint(day).blended(with: Tint(sunset), mood.night * 2)
            : Tint(sunset).blended(with: Tint(night), mood.night * 2 - 1)
    }

    private func drawSky(_ pen: NeighborsPen, _ size: CGSize) {
        let full = Path(CGRect(origin: .zero, size: size))
        pen.context.fill(full, with: .linearGradient(
            Gradient(colors: [sky(0x6FC3F0, 0x6C4A9E, 0x14173A).color, sky(0xD9F1FA, 0xFFB27A, 0x3B3A74).color]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.85)))

        let starlight = max(0, mood.night * 2 - 1)
        if starlight > 0 {
            for index in 0..<46 {
                let x = Double((index * 83 + 17) % 199) / 199 * size.width
                let y = Double((index * 47 + 29) % 211) / 211 * size.height * 0.5
                let twinkle = 0.55 + 0.45 * sin(mood.t * 1.5 + Double(index) * 2.1)
                let radius = index % 5 == 0 ? 1.5 : 0.9
                pen.oval(x, y, radius, radius, .white, starlight * twinkle)
            }
        }

        // The sun sinks as the moon comes up.
        let sunY = size.height * (0.1 + mood.night * 1.05)
        pen.glow(size.width * 0.8, sunY, 90, Tint(0xFFE9A8), 0.7 * (1 - mood.night))
        pen.oval(size.width * 0.8, sunY, 24, 24, sky(0xFFE27A, 0xFFD08A, 0xFFD08A), min(1, 2 - mood.night * 2))
        let moonY = size.height * (0.1 + (1 - mood.night) * 0.6)
        pen.glow(size.width * 0.2, moonY, 70, Tint(0xDDE3FF), 0.5 * starlight)
        pen.oval(size.width * 0.2, moonY, 20, 20, Tint(0xF6F1DC), starlight)
        pen.oval(size.width * 0.2 - 6, moonY - 4, 4, 4, Tint(0xE2DBC0), starlight)
        pen.oval(size.width * 0.2 + 7, moonY + 5, 3, 3, Tint(0xE2DBC0), starlight)

        // Clouds.
        for (index, height) in [0.07, 0.15, 0.04].enumerated() {
            let speed = 5.0 + Double(index) * 2
            let span = size.width + 160
            let x = (mood.t * speed + Double(index) * 190 + 60).truncatingRemainder(dividingBy: span) - 80
            let cloud = pen.at(x, size.height * height + 14, scale: 0.8 + Double(index) * 0.15)
            let tint = sky(0xFFFFFF, 0xFFD3C2, 0x5A5A96)
            for (dx, dy, rx, ry) in [(-20.0, 3.0, 16.0, 9.0), (0, -3, 19, 14), (20, 3, 17, 10), (0, 6, 34, 7)] {
                cloud.oval(dx, dy, rx, ry, tint, 0.8)
            }
        }

        // The rest of the city.
        let placement = Self.placement(in: size)
        let street = placement.origin.y + Self.streetLevel * placement.scale
        let skyline = sky(0xA9D6E8, 0xB77592, 0x26275A)
        let heights = [250.0, 330, 290, 210, 380, 260, 350, 230, 310, 270]
        let width = size.width / Double(heights.count - 1)
        for (index, height) in heights.enumerated() {
            let x = Double(index) * width - width / 2
            pen.box(x, street - height * placement.scale, x + width + 1, street, skyline)
            for row in 0..<Int(height / 26) where (index * 7 + row * 5) % 3 == 0 {
                pen.box(x + width * 0.3, street - (height - 14 - Double(row) * 26) * placement.scale,
                        x + width * 0.3 + 5, street - (height - 22 - Double(row) * 26) * placement.scale,
                        Tint(0xFFDC8C), starlight * 0.7)
            }
        }
    }

    private var brick: Tint { Tint(0xC8644F).blended(with: Tint(0x5E3558), mood.night * 0.75) }
    private var stone: Tint { Tint(0xF3E2CC).blended(with: Tint(0x8D7A9C), mood.night * 0.75) }

    private func drawRoof(_ pen: NeighborsPen) {
        let wood = Tint(0xA8714A).blended(with: Tint(0x4A3556), mood.night * 0.7)
        let woodDark = wood.blended(with: .ink, 0.28)

        // Water tower.
        for x in [72.0, 92, 112] { pen.line([p(x, 172), p(x, 128)], woodDark, width: 3) }
        pen.line([p(72, 166), p(112, 138)], woodDark, width: 1.6)
        pen.line([p(112, 166), p(72, 138)], woodDark, width: 1.6)
        pen.box(64, 88, 120, 132, wood, radius: 2)
        for x in stride(from: 71.0, to: 120, by: 7) { pen.line([p(x, 90), p(x, 130)], woodDark, width: 0.8, 0.6) }
        pen.box(63, 97, 121, 99.5, woodDark)
        pen.box(63, 121, 121, 123.5, woodDark)
        pen.shape([p(59, 89), p(92, 64), p(125, 89)], woodDark)

        // Chimney, puffing gently.
        pen.box(300, 128, 324, 172, brick.blended(with: .ink, 0.1))
        pen.box(296, 124, 328, 131, stone)
        for index in 0..<3 {
            let rise = (mood.t * 0.22 + Double(index) / 3).truncatingRemainder(dividingBy: 1)
            pen.oval(312 + sin(rise * 5 + Double(index)) * 6 + rise * 8, 120 - rise * 46, 4 + rise * 8, 4 + rise * 7,
                     .white, (1 - rise) * 0.45)
        }

        // String lights, waiting for a party.
        let poleTops = [p(140, 122), p(212, 122), p(284, 122)]
        for top in poleTops { pen.line([p(top.x, 172), top], woodDark, width: 2.4) }
        let bulbs = [Tint(0xFFD166), Tint(0xEF6F6C), Tint(0x6FD3C1), Tint(0xF7A8D0)]
        for span in 0..<2 {
            let start = poleTops[span], end = poleTops[span + 1]
            pen.curve(start, p((start.x + end.x) / 2, 152), end, .ink, width: 1, 0.7)
            for index in 1..<6 {
                let along = Double(index) / 6
                let x = mix(start.x, end.x, along)
                let y = 122 + 2 * along * (1 - along) * 30 + 3.5
                let tint = bulbs[(index + span) % bulbs.count]
                let flicker = 0.75 + 0.25 * sin(mood.t * 2 + Double(index * 3 + span))
                pen.glow(x, y, 12, tint, mood.night * 0.75 * flicker)
                pen.oval(x, y, 2.6, 3.2, tint)
            }
        }

        // Two pigeons who appreciate a good tune.
        for (index, x) in [228.0, 260].enumerated() {
            let bob = mood.bounce * 3 * mood.music
            let peck = mood.t.truncatingRemainder(dividingBy: 5 + Double(index) * 2) < 0.5 ? 26.0 : 0
            let body = Tint(index == 0 ? 0x8E99B0 : 0xB6BDCB)
            let bird = pen.at(x, 172)
            bird.line([p(-1.5, -4), p(-1.5, 0)], Tint(0xE8875A), width: 1.2)
            bird.line([p(2, -4), p(2, 0)], Tint(0xE8875A), width: 1.2)
            bird.oval(0, -8, 8, 5.4, body)
            bird.shape([p(-6, -10), p(-15, -5), p(-5, -5)], body.blended(with: .ink, 0.2))
            let head = bird.at(0, bob * 0.6).turned(peck * (1 - mood.music), around: 4, -9)
            head.line([p(5, -9), p(7, -15)], Tint(0x5E9C8C), width: 5)
            head.oval(7.5, -16.5, 3.7, 3.5, body)
            head.shape([p(10.5, -17.5), p(14.5, -15.8), p(10.5, -15)], Tint(0xF0A45C))
            head.oval(8.7, -17.2, 0.8, 0.8, .ink)
        }
    }

    private func drawWalls(_ pen: NeighborsPen) {
        pen.box(25, 180, 365, Self.streetLevel, brick)
        // A few courses of brick show at the edges.
        let mortar = brick.blended(with: .ink, 0.16)
        for (index, y) in stride(from: 186.0, to: 536, by: 9).enumerated() {
            let inset = index.isMultiple(of: 2) ? 5.0 : 9
            pen.box(25, y, 25 + inset, y + 1, mortar)
            pen.box(365 - inset, y, 365, y + 1, mortar)
        }
        for y in [292.0, 412, 532] { pen.box(20, y, 370, y + 8, stone, radius: 1.5) }
        pen.box(15, 170, 375, 180, stone, radius: 2)
        pen.box(20, 177, 370, 181, stone.blended(with: .ink, 0.2))
    }

    private func drawDoorPlate(_ apartment: String, _ pen: NeighborsPen) {
        let room = Self.room(apartment)
        let x = apartment.hasSuffix("A") ? room.minX + 15 : room.maxX - 15
        pen.box(x - 10, room.minY + 5, x + 10, room.minY + 17, Tint(0xD9A441), radius: 3)
        pen.text(apartment, x, room.minY + 11, size: 8.5, .ink, weight: .heavy)
    }

    // MARK: Apartments

    private func wallsAndFloor(_ pen: NeighborsPen, wall: Tint, floor: Tint) {
        pen.box(0, 0, 156, 98, wall)
        pen.box(0, 95, 156, 98, wall.blended(with: .white, 0.45))
        pen.box(0, 98, 156, 112, floor)
        pen.box(0, 98, 156, 100, floor.blended(with: .ink, 0.18))
    }

    /// Evening dims the room and leaves the lamp glowing.
    private func lamplight(_ pen: NeighborsPen, x: Double, y: Double) {
        pen.box(0, 0, 156, 112, Tint(0x2A1F55), mood.night * 0.16)
        pen.glow(x, y, 80, Tint(0xFFD98A), 0.12 + mood.night * 0.4)
    }

    private func drawPruittsRoom(_ pen: NeighborsPen) {
        wallsAndFloor(pen, wall: Tint(0xA9BFA6), floor: Tint(0x8A6248))
        for x in stride(from: 4.0, to: 156, by: 13) { pen.box(x, 0, x + 5, 95, Tint(0x9DB49B)) }

        // Grandfather clock.
        let wood = Tint(0x6E4632), woodDark = Tint(0x573525)
        pen.box(111, 26, 139, 103, wood, radius: 3)
        pen.shape([p(108, 28), p(125, 15), p(142, 28)], woodDark)
        pen.oval(125, 40, 9.5, 9.5, Tint(0xF7F2E6))
        pen.line([p(125, 40), p(125, 34)], .ink, width: 1.4)
        pen.line([p(125, 40), p(129, 42)], .ink, width: 1.4)
        pen.box(116, 55, 134, 93, woodDark, radius: 2)
        let pendulum = pen.turned(sin(mood.t * .pi) * 11, around: 125, 55)
        pendulum.line([p(125, 56), p(125, 82)], Tint(0xF6BE4B), width: 1.4)
        pendulum.oval(125, 83, 4.4, 4.4, Tint(0xF6BE4B))
        pen.box(108, 100, 142, 106, woodDark, radius: 1.5)

        // His favorite piece of art.
        pen.box(12, 30, 50, 56, Tint(0xD9A441), radius: 1.5)
        pen.box(14.5, 32.5, 47.5, 53.5, Tint(0xFBF6EA))
        pen.text("QUIET", 31, 39.5, size: 8.5, .ink, weight: .black, design: .serif)
        pen.text("PLEASE", 31, 47.5, size: 7, .ink, weight: .black, design: .serif)

        // A single, well-disciplined cactus.
        pen.box(18, 84, 44, 87, wood, radius: 1)
        pen.line([p(22, 87), p(22, 106)], wood, width: 2.4)
        pen.line([p(40, 87), p(40, 106)], wood, width: 2.4)
        pen.box(25, 75, 37, 84, Tint(0xD9694F), radius: 2)
        pen.box(27.5, 60, 34.5, 76, Tint(0x4F8F62), radius: 3.5)
        pen.oval(31, 59.5, 2.4, 2, Tint(0xF58FB0))

        pen.oval(80, 106, 29, 4.4, Tint(0x7C3543))
        lamplight(pen, x: 78, y: 20)
        Neighbor.pruitt.draw(pen.at(80, rug), mood)
    }

    /// A room for four mice, furnished with things people lost.
    private func drawMiceRoom(_ pen: NeighborsPen) {
        wallsAndFloor(pen, wall: Tint(0xFBE3A1), floor: Tint(0xB98254))
        for row in 0..<7 {
            for column in 0..<9 {
                let x = Double(column) * 19 + (row.isMultiple(of: 2) ? 4 : 13), y = Double(row) * 14 + 8
                pen.shape([p(x - 2.4, y + 1.8), p(x + 2.6, y + 1.8), p(x + 2.6, y - 1.6)], Tint(0xF3CE74), 0.75)
            }
        }

        // Fairy lights.
        pen.curve(p(0, 6), p(39, 22), p(78, 6), Tint(0x6E4632), width: 0.9)
        pen.curve(p(78, 6), p(117, 22), p(156, 6), Tint(0x6E4632), width: 0.9)
        for index in 0..<10 {
            let along = (Double(index % 5) + 0.5) / 5, x = (index < 5 ? 0 : 78) + along * 78
            let y = 6 + 32 * along * (1 - along) + 2
            let tint = [Tint(0xEF6F6C), Tint(0x6FB3E0), Tint(0xF58FB0), Tint(0x6CC19A)][index % 4]
            let shine = 0.35 + 0.25 * sin(mood.t * 2 + Double(index) * 1.7) + mood.music * 0.25
            pen.glow(x, y, 9, tint, shine)
            pen.oval(x, y, 1.9, 2.4, tint)
        }

        // The official paperwork.
        pen.line([p(60, 28), p(68, 23), p(76, 28)], Tint(0x6E4632), width: 0.8)
        pen.box(48, 28, 88, 41, Tint(0x6E4632), radius: 2)
        pen.box(49.5, 29.5, 86.5, 39.5, Tint(0xFFFDF5), radius: 1)
        pen.text("VACANT", 68, 34.6, size: 7, Tint(0xD0473F), weight: .black)

        // A shelf with a matchbox bed, a thimble of flowers and the good cheese.
        let wood = Tint(0x8A5638), shelf = pen.at(0, -10)
        shelf.box(6, 56, 48, 59, wood, radius: 1)
        shelf.box(9, 46, 34, 56, Tint(0x3F7FB5), radius: 1)
        shelf.box(11, 44, 32, 50, .white, radius: 2)
        shelf.box(18, 44.5, 32, 51, Tint(0xEF8FA5), radius: 1.5)
        shelf.box(37, 50, 44, 56, Tint(0xAEB6C6), radius: 1.2)
        for (x, y, tint) in [(38.5, 45.0, 0xEF6F6C), (42.5, 43.5, 0xF58FB0)] {
            shelf.line([p(40.5, 50), p(x, y)], Tint(0x4F8F62), width: 0.8)
            shelf.oval(x, y, 1.9, 1.9, Tint(tint))
        }
        shelf.box(104, 56, 148, 59, wood, radius: 1)
        shelf.shape([p(108, 56), p(130, 56), p(130, 43)], Tint(0xF6BE4B))
        shelf.oval(125, 52, 2.2, 2.2, Tint(0xD9983A))
        shelf.oval(118.5, 54, 1.3, 1.3, Tint(0xD9983A))
        // A spool of thread, for a table.
        shelf.box(136, 46, 144, 56, Tint(0x6FB3B8))
        shelf.box(134.5, 44.5, 145.5, 47, wood, radius: 0.8)
        shelf.box(134.5, 54, 145.5, 56, wood, radius: 0.8)

        // Their stage is a book somebody stopped reading.
        pen.box(8, 96, 148, 107, Tint(0x2F8F8C), radius: 2)
        pen.box(11, 98.5, 148, 104.5, Tint(0xFFF6E3), radius: 1)
        pen.box(8, 95, 148, 98.5, Tint(0x3AA6A2), radius: 1.5)

        lamplight(pen, x: 78, y: 22)
        Neighbor.mice.draw(pen.at(76, 96), mood)
    }

    private func drawEmptyRoom(_ pen: NeighborsPen) {
        wallsAndFloor(pen, wall: Tint(0xE9DFD3), floor: Tint(0xB8926C))
        // Half-painted wall.
        pen.box(84, 0, 156, 95, Tint(0xBFD9E8))
        for (index, x) in stride(from: 78.0, to: 88, by: 3).enumerated() {
            pen.box(x, Double(index * 23 % 40), 90, Double(index * 23 % 40) + 34, Tint(0xBFD9E8), radius: 2)
        }

        // A bare bulb.
        let bulb = pen.turned(sin(mood.t * 1.2) * 3 + mood.sway * 4 * mood.music, around: 52, 0)
        bulb.line([p(52, 0), p(52, 20)], .ink, width: 1)
        bulb.oval(52, 24, 4, 5, Tint(0xFFF0B8))
        bulb.glow(52, 24, 26, Tint(0xFFE9A0), 0.35 + mood.night * 0.3)

        // Ladder and paint.
        let wood = Tint(0xD9A566)
        pen.line([p(118, 105), p(129, 36)], wood, width: 3)
        pen.line([p(147, 105), p(136, 36)], wood, width: 3)
        for step in 0..<5 {
            let along = Double(step + 1) / 6
            pen.line([p(mix(118, 129, along), mix(105, 36, along)), p(mix(147, 136, along), mix(105, 36, along))], wood, width: 2.4)
        }
        pen.box(98, 92, 112, 106, Tint(0x9AA3B5), radius: 2)
        pen.box(98, 92, 112, 95.5, Tint(0x5FA8CC), radius: 1)

        // The first boxes have already arrived.
        let card = Tint(0xD2A06B), cardDark = Tint(0xB88350)
        pen.box(12, 74, 50, 106, card, radius: 1)
        pen.box(28, 74, 34, 106, cardDark, 0.5)
        pen.box(46, 86, 74, 106, cardDark, radius: 1)
        pen.text("FRAGILE", 60, 96, size: 5, Tint(0x7B4A25), weight: .black)

        pen.box(20, 34, 70, 60, .white, radius: 3)
        pen.box(20, 34, 70, 43, Tint(0xEF6F6C), radius: 3)
        pen.text("NEW NEIGHBOR", 45, 38.8, size: 5.4, .white, weight: .black)
        pen.text("SOON!", 45, 51.5, size: 11, .ink, weight: .black)
        pen.box(0, 0, 156, 112, Tint(0x2A1F55), mood.night * 0.3)
    }

    private func drawOkaforsRoom(_ pen: NeighborsPen) {
        wallsAndFloor(pen, wall: Tint(0xF7C6B4), floor: Tint(0x9A6A48))
        for row in 0..<8 {
            for column in 0..<14 {
                pen.oval(Double(column) * 12 + (row.isMultiple(of: 2) ? 3 : 9), Double(row) * 12 + 7, 1.2, 1.2, Tint(0xEDA48F), 0.8)
            }
        }

        // Family photos.
        for (x, y, width, height, tint) in [(14.0, 22.0, 20.0, 25.0, 0x6FB3B8), (38, 18, 17, 17, 0xF6BE4B), (38, 39, 17, 13, 0xD63F7C)] {
            pen.box(x, y, x + width, y + height, Tint(0x7B4B33), radius: 1.5)
            pen.box(x + 2, y + 2, x + width - 2, y + height - 2, Tint(tint))
            pen.oval(x + width / 2, y + height * 0.44, 3, 3.2, Tint(0x8A5638))
            pen.box(x + width / 2 - 4.6, y + height * 0.64, x + width / 2 + 4.6, y + height - 2, .white, radius: 2)
        }

        // Floor lamp.
        pen.line([p(143, 104), p(143, 44)], Tint(0x7B4B33), width: 2)
        pen.oval(143, 105, 8, 2, Tint(0x7B4B33))
        pen.shape([p(136, 28), p(150, 28), p(156, 46), p(130, 46)], Tint(0xFFE3A3))

        pen.oval(76, 106, 66, 5.2, Tint(0xD63F7C))
        pen.oval(76, 106, 58, 4, Tint(0xF6BE4B))
        lamplight(pen, x: 143, y: 40)
        Neighbor.okafor.draw(pen.at(92, rug), mood)
        Neighbor.drawCat(pen.at(32, rug), mood)
    }

    /// The student's room. Only a silhouette shows through the curtain, so it can be anyone.
    private func drawMusicRoom(_ pen: NeighborsPen) {
        let glow = Tint(0xFFE3A0)
        pen.box(0, 0, 156, 112, glow)
        pen.glow(80, 48, 95, .white, 0.55 + 0.15 * mood.bounce * mood.music)

        player.draw(pen.at(74, 112), mood, Tint(0xB87A3E))

        // Curtains.
        let curtain = Tint(0xE2574C), fold = Tint(0xC4443B)
        let drift = sin(mood.t * 0.8) * 1.5
        for side in [0.0, 1.0] {
            let edge = side == 0 ? 0.0 : 156
            let inward = side == 0 ? 1.0 : -1
            pen.fill(Path { path in
                path.move(to: p(edge, 0))
                path.addLine(to: p(edge + inward * 34, 0))
                path.addQuadCurve(to: p(edge + inward * (20 + drift), 112), control: p(edge + inward * 28, 70))
                path.addLine(to: p(edge, 112))
            }, curtain)
            for x in [9.0, 18, 26] {
                pen.curve(p(edge + inward * x, 0), p(edge + inward * x * 0.9, 60),
                          p(edge + inward * (x * 0.65 + drift * 0.6), 112), fold, width: 2)
            }
        }
        pen.box(0, 0, 156, 6, fold)
        for x in stride(from: 6.0, to: 156, by: 12) { pen.oval(x, 6, 6, 4.5, fold) }
    }

    private func drawGussRoom(_ pen: NeighborsPen) {
        wallsAndFloor(pen, wall: Tint(0xCFE3C8), floor: Tint(0xB98A5E))
        // Tiles behind the oven.
        for row in 0..<4 {
            for column in 0..<5 {
                pen.box(100 + Double(column) * 12, 47 + Double(row) * 12, 110.6 + Double(column) * 12, 57.6 + Double(row) * 12, .white, radius: 1, 0.55)
            }
        }
        // Oven, always on.
        pen.box(112, 62, 156, 106, Tint(0x5C6478), radius: 3)
        pen.box(112, 62, 156, 70, Tint(0x474E61), radius: 3)
        for x in [119.0, 127, 135] { pen.oval(x, 66, 2, 2, Tint(0xE4E7EF)) }
        let fire = 0.8 + 0.2 * sin(mood.t * 3.1)
        pen.box(118, 76, 156, 98, Tint(0x3A2430), radius: 2)
        pen.box(120, 78, 156, 96, Tint(0xFF9A3D), radius: 1.5, fire)
        pen.oval(134, 91, 9, 5, Tint(0xD98B3E))
        pen.oval(152, 91, 7, 5, Tint(0xD98B3E))

        // Shelf of bread.
        pen.box(28, 42, 98, 45, Tint(0x9A6A48), radius: 1)
        for x in [38.0, 88] { pen.line([p(x, 45), p(x, 50)], Tint(0x7B4B33), width: 2) }
        pen.oval(35, 37, 7, 5.4, Tint(0xD98B3E))
        pen.oval(84, 36, 8, 6.4, Tint(0xC4732F))
        pen.line([p(81, 33), p(87, 38)], Tint(0xF5C98A), width: 1.2)
        pen.line([p(87, 33), p(81, 38)], Tint(0xF5C98A), width: 1.2)

        // The night shift needs a sleep mask, hung up by the door.
        pen.curve(p(8, 60), p(18, 50), p(28, 60), .ink, width: 1)
        pen.oval(13.5, 62, 6, 4.4, Tint(0x6A4FA0))
        pen.oval(22.5, 62, 6, 4.4, Tint(0x6A4FA0))
        pen.text("z", 13.5, 61.5, size: 5, .white)
        pen.text("z", 22.5, 61.5, size: 5, .white)

        lamplight(pen, x: 134, y: 86)
        Neighbor.gus.draw(pen.at(62, rug), mood)
    }

    private func drawBeasRoom(_ pen: NeighborsPen) {
        wallsAndFloor(pen, wall: Tint(0x9CCBEE), floor: Tint(0xC99A6B))
        for (x, y) in [(60.0, 60.0), (112, 62), (102, 34), (64, 32), (146, 40), (8, 66)] {
            pen.fill(star(p(x, y), 4), .white, 0.7)
        }

        // Bunting.
        pen.curve(p(0, 4), p(78, 26), p(156, 4), .white, width: 1.2)
        let flags = [Tint(0xEF5B5B), Tint(0xFFC83D), Tint(0x4FB286), Tint(0xF58FB0)]
        for index in 1..<11 {
            let along = Double(index) / 11
            let x = along * 156, y = 4 + 2 * along * (1 - along) * 22
            let flutter = sin(mood.t * 2 + Double(index)) * 1.4
            pen.shape([p(x - 5, y), p(x + 5, y), p(x + flutter, y + 10)], flags[index % flags.count])
        }

        // A portrait of the neighbors' cat.
        let art = pen.turned(-5, around: 29, 46)
        art.box(14, 32, 44, 60, .white, radius: 1)
        art.box(24, 29, 34, 35, Tint(0xFFE48A), 0.9)
        art.oval(29, 47, 7, 6, Tint(0xF3A04E))
        art.shape([p(22.5, 46), p(23, 37), p(28, 42)], Tint(0xF3A04E))
        art.shape([p(35.5, 46), p(35, 37), p(30, 42)], Tint(0xF3A04E))
        art.oval(26.5, 46, 1, 1, .ink)
        art.oval(31.5, 46, 1, 1, .ink)
        art.line([p(16, 57), p(42, 57)], Tint(0x4FB286), width: 1.6)

        // Blocks and a ball.
        for (x, y, letter, tint) in [(8.0, 92.0, "B", 0xEF5B5B), (22, 92, "E", 0x4FB286), (15, 78, "A", 0xFFC83D)] {
            pen.box(x, y, x + 13.4, y + 13.4, Tint(tint), radius: 2)
            pen.text(letter, x + 6.7, y + 6.9, size: 9, .white, weight: .black)
        }
        pen.oval(141, 97, 9, 9, Tint(0xEF5B5B))
        pen.curve(p(133, 94), p(141, 101), p(149, 94), .white, width: 2.6)

        pen.oval(86, 106, 46, 4.6, Tint(0x6FA9D8))
        lamplight(pen, x: 86, y: 10)
        Neighbor.bea.draw(pen.at(86, rug), mood)
    }

    private func star(_ center: CGPoint, _ radius: Double) -> Path {
        Path { path in
            path.addLines((0..<10).map { index in
                let angle = Double(index) * .pi / 5 - .pi / 2
                let reach = index.isMultiple(of: 2) ? radius : radius * 0.45
                return p(center.x + cos(angle) * reach, center.y + sin(angle) * reach)
            })
            path.closeSubpath()
        }
    }

    // MARK: Ground floor

    private func drawLobby(_ pen: NeighborsPen) {
        let facade = Tint(0x3F6E73).blended(with: Tint(0x27304F), mood.night * 0.7)
        let trim = facade.blended(with: .white, 0.16)
        let lit = Tint(0xBFE3EA).blended(with: Tint(0xFFD98A), min(1, mood.night * 1.6))
        pen.box(25, 540, 365, 640, facade)
        pen.box(25, 628, 365, 640, facade.blended(with: .ink, 0.25))

        // Shop-style windows on both sides of the door.
        for x in [40.0, 262] {
            pen.box(x, 562, x + 88, 622, trim, radius: 3)
            pen.box(x + 4, 566, x + 84, 618, lit, radius: 2)
        }
        // Left: a wall of mailboxes.
        for row in 0..<2 {
            for column in 0..<3 {
                let left = 52.0 + Double(column) * 22, top = 574.0 + Double(row) * 18
                pen.box(left, top, left + 19, top + 15, Tint(0xD9A441), radius: 1.5)
                pen.box(left + 4, top + 4, left + 15, top + 5.6, Tint(0x8A6420))
                pen.oval(left + 9.5, top + 10, 1.3, 1.3, Tint(0x8A6420))
            }
        }
        pen.box(60, 570, 66, 579, .white)          // someone has mail
        // Right: a window seat with plants.
        pen.box(266, 606, 346, 618, Tint(0x9A6A48))
        for (x, height, tint) in [(282.0, 22.0, 0x4F8F62), (306, 28, 0x3E7D58), (330, 19, 0x67A872)] {
            pen.box(x - 6, 597, x + 6, 607, Tint(0xD9694F), radius: 2)
            for lean in [-9.0, 0, 9] {
                let drift = sin(mood.t * 1.1 + x) * 1.2
                pen.curve(p(x, 598), p(x + lean * 0.3, 598 - height * 0.7), p(x + lean + drift, 598 - height + abs(lean) * 0.6), Tint(tint), width: 4)
            }
        }

        // Front door and steps.
        pen.box(152, 566, 238, 640, trim, radius: 3)
        pen.box(157, 570, 194, 632, Tint(0xE2574C), radius: 1.5)
        pen.box(196, 570, 233, 632, Tint(0xE2574C), radius: 1.5)
        pen.box(163, 577, 188, 608, lit, radius: 11)
        pen.box(202, 577, 227, 608, lit, radius: 11)
        pen.oval(190, 613, 2, 2, Tint(0xF6BE4B))
        pen.oval(200, 613, 2, 2, Tint(0xF6BE4B))
        pen.box(146, 632, 244, 641, stone, radius: 1.5)
        pen.box(138, 640, 252, 649, stone.blended(with: .ink, 0.12), radius: 1.5)
        pen.glow(195, 600, 74, Tint(0xFFD98A), mood.night * 0.4)

        // Awning with the building's name.
        let awning = Tint(0xE2574C).blended(with: Tint(0x7A2F55), mood.night * 0.45)
        pen.shape([p(142, 546), p(248, 546), p(258, 566), p(132, 566)], awning)
        for index in 0..<7 {
            pen.oval(141 + Double(index) * 18, 566, 9, 5, index.isMultiple(of: 2) ? stone : awning.blended(with: .ink, 0.12))
        }
        pen.text("CLEF COURT", 195, 556.5, size: 11.5, .white, weight: .heavy, design: .serif)

        // Topiaries and a street lamp.
        for x in [134.0, 256] {
            pen.box(x - 7, 626, x + 7, 641, Tint(0xD9A441), radius: 2)
            pen.line([p(x, 627), p(x, 612)], Tint(0x6E4632), width: 2.4)
            pen.oval(x, 607, 10, 10, Tint(0x4F8F62).blended(with: Tint(0x2A4A55), mood.night * 0.6))
        }
        let iron = Tint(0x3B3A52)
        pen.line([p(378, 664), p(378, 556)], iron, width: 3.4)
        pen.box(372, 658, 384, 666, iron, radius: 1.5)
        pen.glow(378, 546, 60, Tint(0xFFE3A0), mood.night * 0.7)
        pen.oval(378, 546, 8, 9, Tint(0xFFF3CF))
        pen.box(371, 534, 385, 539, iron, radius: 2)
    }

    // MARK: Music

    /// Notes drift out of the student's room and up through the whole building.
    private func drawFloatingNotes(_ pen: NeighborsPen) {
        guard mood.music > 0.01 else { return }
        let tints = [Tint(0xFFFFFF), Tint(0xFFD84F), Tint(0xFF8FA8), Tint(0x9BF0DC)]
        for index in 0..<11 {
            let progress = (mood.t * 0.16 + Double(index) / 11).truncatingRemainder(dividingBy: 1)
            let target = 60.0 + Double(index * 97 % 280)
            let x = mix(112, target, min(1, progress * 1.5)) + sin(progress * 11 + Double(index)) * 9
            let y = 480 - progress * 360
            let fade = min(1, progress * 6) * min(1, (1 - progress) * 4) * mood.music
            let note = pen.at(x, y, scale: 0.9 + Double(index % 3) * 0.18, degrees: sin(mood.t * 2 + Double(index)) * 12)
            drawNote(note.at(0.9, 1.1), .ink, fade * 0.3, beamed: index.isMultiple(of: 3))
            drawNote(note, tints[index % tints.count], fade, beamed: index.isMultiple(of: 3))
        }
    }

    private func drawNote(_ pen: NeighborsPen, _ tint: Tint, _ opacity: Double, beamed: Bool) {
        let pen = pen.faded(opacity)
        pen.turned(-20, around: -3, 5).oval(-3, 5, 4, 3, tint)
        pen.line([p(0.4, 4), p(0.4, -9)], tint, width: 1.6)
        if beamed {
            pen.turned(-20, around: 7, 3).oval(7, 3, 4, 3, tint)
            pen.line([p(10.4, 2), p(10.4, -11)], tint, width: 1.6)
            pen.line([p(0.4, -8.4), p(10.4, -10.4)], tint, width: 3.4)
        } else {
            pen.curve(p(0.4, -9), p(2, -4), p(6.5, -2), tint, width: 2)
        }
    }
}

/// The student, seen only as a shadow through the curtain, playing something like their instrument.
enum PlayerSilhouette {
    case violin, cello, piano, flute, clarinet, brass, guitar, drums, mallets, harp, singing

    /// Draws the player with their feet at the pen's origin. They play when there's music.
    func draw(_ pen: NeighborsPen, _ mood: NeighborsMood, _ shadow: Tint) {
        let music = mood.music, stroke = mood.sway * 9
        let body = pen.turned(mood.sway * 3 * music + sin(mood.t) * 0.6, around: 0, 0)
        let isSeated = self == .piano || self == .cello || self == .harp || self == .drums
        let lift = isSeated ? 6.0 : 0       // sitting down brings the head lower

        func arm(_ side: Double, _ elbow: CGPoint, _ hand: CGPoint) {
            body.curve(p(side * 10, -49 + lift), elbow, hand, shadow, width: 6.5)
        }
        func stand(_ x: Double) {
            pen.line([p(x, 0), p(x, -46)], shadow, width: 2.4)
            pen.shape([p(x - 15, -65), p(x + 13, -69), p(x + 15, -46), p(x - 13, -42)], shadow)
        }
        /// Fingers that move while playing.
        let fingers = sin(mood.beat * 4 * .pi) * 1.8 * music

        body.box(-15, -56 + lift, 15, 4, shadow, radius: 11)
        body.oval(0, -69 + lift, 12, 13, shadow)

        switch self {
        case .violin:
            stand(54)
            body.line([p(9, -56), p(33, -61)], shadow, width: 5)
            body.oval(10, -57, 8, 5, shadow)
            let tip = mix(p(-24, 6), p(26 + stroke, -70 - stroke * 0.5), music)
            let frog = mix(p(-17, -26), p(-22 + stroke, -44 - stroke * 0.5), music)
            body.line([frog, tip], shadow, width: 1.8)
            arm(-1, p(-27, -34), frog)
            arm(1, p(28, -38), p(30, -58))
        case .cello:
            stand(58)
            body.line([p(11, -4), p(5, -84)], shadow, width: 4)
            body.oval(13, -19, 15, 15, shadow)
            body.oval(11, -38, 11, 11, shadow)
            let frog = p(-22 + stroke * music, -24), tip = p(38 + stroke * music, -32)
            body.line([frog, tip], shadow, width: 1.8)
            arm(-1, p(-28, -38), frog)
            arm(1, p(24, -50), p(8, -66 + fingers))
        case .piano:
            pen.box(30, -72, 58, 0, shadow, radius: 2)
            pen.box(16, -33, 40, -26, shadow, radius: 1.5)
            pen.box(-22, -12, 12, -7, shadow, radius: 2)
            arm(1, p(18, -34), p(26, -36 + fingers * 1.6))
            arm(-1, p(8, -30), p(21, -36 - fingers * 1.6))
        case .flute:
            stand(-52)
            body.line([p(-7, -63), p(37, -59)], shadow, width: 3.2)
            arm(1, p(30, -42), p(28, -58 + fingers))
            arm(-1, p(4, -40), p(14, -59 - fingers))
        case .clarinet:
            stand(54)
            body.line([p(8, -61), p(27, -22)], shadow, width: 4)
            body.shape([p(23, -26), p(30, -29), p(36, -16), p(25, -11)], shadow)
            arm(1, p(30, -46), p(19, -40 + fingers))
            arm(-1, p(10, -28), p(23, -31 - fingers))
        case .brass:
            stand(-52)
            body.line([p(9, -63), p(42, -65)], shadow, width: 3.4)
            body.shape([p(36, -67), p(52, -77), p(52, -53), p(36, -63)], shadow)
            body.box(17, -65, 33, -54, shadow, radius: 5)
            arm(1, p(30, -36), p(27, -56 + fingers))
            arm(-1, p(12, -34), p(20, -55 - fingers))
        case .guitar:
            stand(56)
            body.oval(-3, -27, 14, 12, shadow)
            body.oval(11, -31, 10, 9, shadow)
            body.line([p(12, -32), p(42, -49)], shadow, width: 4.4)
            body.line([p(41, -49), p(47, -52)], shadow, width: 7)
            arm(-1, p(-30, -34), p(-3 + fingers, -29 + mood.sway * 5 * music))
            arm(1, p(28, -30), p(33, -44 + fingers))
        case .drums:
            for x in [-28.0, 30] {
                pen.box(x - 15, -28, x + 15, -10, shadow, radius: 3)
                pen.line([p(x - 9, -10), p(x - 12, 0)], shadow, width: 2)
                pen.line([p(x + 9, -10), p(x + 12, 0)], shadow, width: 2)
            }
            for side in [-1.0, 1.0] {
                let raised = max(0, side * mood.sway) * 14 * music
                let hand = p(side * 22, -36 - raised * 0.6)
                body.line([hand, p(side * 35, -31 - raised * 1.7)], shadow, width: 2)
                arm(side, p(side * 27, -40), hand)
            }
        case .mallets:
            pen.box(-44, -32, 44, -26, shadow, radius: 1.5)
            for x in [-36.0, 36] { pen.line([p(x, -26), p(x, 0)], shadow, width: 3) }
            for side in [-1.0, 1.0] {
                let raised = max(0, side * mood.sway) * 12 * music
                let hand = p(side * 17, -42 - raised * 0.5)
                body.line([hand, p(side * 27, -36 - raised * 1.4)], shadow, width: 1.8)
                body.oval(side * 27, -36 - raised * 1.4, 3, 3, shadow)
                arm(side, p(side * 27, -46), hand)
            }
        case .harp:
            pen.context.stroke(Path { path in
                path.move(to: p(14, -4))
                path.addLine(to: p(20, -66))
                path.addQuadCurve(to: p(50, -88), control: p(38, -62))
                path.addLine(to: p(40, -4))
                path.closeSubpath()
            }, with: .color(shadow.color), lineWidth: 4)
            for x in stride(from: 24.0, to: 42, by: 4) { pen.line([p(x, -8), p(x + 1, -68)], shadow, width: 0.7) }
            arm(1, p(20, -36), p(27, -46 + fingers * 1.6))
            arm(-1, p(12, -28), p(23, -34 - fingers * 1.6))
        case .singing:
            stand(54)
            arm(-1, p(-30, -40), mix(p(-15, -18), p(-32, -56 + mood.sway * 6), music))
            arm(1, p(28, -40), mix(p(15, -18), p(28, -52 - mood.sway * 6), music))
        }
    }
}
