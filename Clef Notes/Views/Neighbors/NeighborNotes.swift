import SwiftUI

extension NeighborLetter {
    var font: Font {
        switch author {
        case .okafor: .custom("BradleyHandITCTT-Bold", size: 23, relativeTo: .title3)
        case .pruitt: .custom("AmericanTypewriter", size: 18, relativeTo: .body)
        case .bea: .custom("ChalkboardSE-Bold", size: 23, relativeTo: .title3)
        case .mice: .custom("Noteworthy-Light", size: 22, relativeTo: .title3)
        case .gus: .custom("MarkerFelt-Thin", size: 22, relativeTo: .title3)
        case .lupe: .custom("Courier-Bold", size: 17, relativeTo: .body)
        }
    }

    var inkTint: Tint {
        switch author {
        case .okafor: Tint(0x2F4B8F)
        case .pruitt: Tint(0x2B2333)
        case .bea: Tint(0xD0473F)
        case .mice: Tint(0x8A3B5E)
        case .gus: Tint(0x7B3F1D)
        case .lupe: Tint(0x24588A)
        }
    }

    var paperTint: Tint {
        switch author {
        case .okafor: Tint(0xFFF1E3)
        case .pruitt: Tint(0xF5F2EA)
        case .bea: Tint(0xFFF7C9)
        case .mice: Tint(0xE9F5EC)
        case .gus: Tint(0xEBD3A9)
        case .lupe: Tint(0xFFFFFF)
        }
    }
}

/// The paper itself: a sheet that suits whoever wrote on it.
struct NeighborNotePaper: View {
    let note: NeighborLetter

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(note.text)
                .font(note.font)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Text("— \(note.signature)")
                .font(note.font)
                .scaleEffect(0.82, anchor: .trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .foregroundStyle(note.inkTint.color)
        .padding(.horizontal, 26)
        .padding(.top, 34)
        .padding(.bottom, 26)
        .frame(maxWidth: .infinity)
        .background { paper }
        .accessibilityElement(children: .combine)
    }

    private var paper: some View {
        Canvas { context, size in
            let pen = NeighborsPen(context: context)
            pen.box(0, 0, size.width, size.height, note.paperTint, radius: 5)
            switch note.author {
            case .okafor:
                for x in stride(from: 9.0, to: size.width - 4, by: 14) {
                    pen.oval(x, 9, 2.6, 2.6, Tint(0xD63F7C), 0.7)
                    pen.oval(x, size.height - 9, 2.6, 2.6, Tint(0x1F8A8C), 0.7)
                }
            case .pruitt:
                pen.box(18, 16, size.width - 18, 17.5, .ink, 0.5)
                pen.box(18, 19.5, size.width - 18, 20.2, .ink, 0.5)
                pen.context.stroke(Path(ellipseIn: CGRect(x: size.width - 74, y: size.height - 96, width: 52, height: 48)),
                                   with: .color(Tint(0x9A6A48).color.opacity(0.18)), lineWidth: 4)
            case .bea:
                for y in stride(from: 40.0, to: size.height - 8, by: 29) {
                    pen.box(0, y, size.width, y + 1, Tint(0x7FB8E0), 0.45)
                }
                let doodle = pen.at(34, size.height - 26, scale: 0.9, degrees: -10)
                doodle.shape([p(-14, 0), p(-22, -8), p(-21, 8)], Tint(0x5FA8CC))
                doodle.oval(0, 0, 16, 8, Tint(0x5FA8CC))
                doodle.shape([p(-4, -6), p(3, -16), p(7, -5)], Tint(0x5FA8CC))
                doodle.oval(9, -2, 1.4, 1.4, .ink)
                doodle.line([p(6, 3), p(9, 5), p(11, 2.5), p(14, 4)], .white, width: 1.2)
            case .mice:
                // The back of a postage stamp, with paw prints across the corner.
                for x in stride(from: 7.0, to: size.width, by: 14) {
                    for y in [0, size.height] { pen.oval(x, y, 3.4, 3.4, Tint(0xB9D8C2)) }
                }
                for (index, x) in stride(from: 26.0, to: 104, by: 19).enumerated() {
                    let paw = pen.at(x, size.height - (index.isMultiple(of: 2) ? 20 : 29), degrees: 78)
                    paw.oval(0, 0, 3.2, 2.7, Tint(0xF5A6B0))
                    for (dx, dy) in [(-3.4, -3.6), (0, -5), (3.4, -3.6)] { paw.oval(dx, dy, 1.3, 1.5, Tint(0xF5A6B0)) }
                }
            case .gus:
                // Written on a bread bag, with flour on it.
                for x in stride(from: 0.0, to: size.width, by: 12) {
                    pen.shape([p(x, 0), p(x + 6, 6), p(x + 12, 0)], Tint(0xD0B07C))
                }
                for index in 0..<14 {
                    let x = Double((index * 71 + 13) % 97) / 97 * size.width, y = Double((index * 43 + 7) % 89) / 89 * size.height
                    pen.oval(x, y, 2 + Double(index % 3) * 1.4, 1.6 + Double(index % 3), .white, 0.55)
                }
            case .lupe:
                // A work order.
                pen.box(0, 0, size.width, 20, Tint(0x2F6FA8), radius: 5)
                pen.box(0, 12, size.width, 20, Tint(0x2F6FA8))
                pen.text("CLEF COURT  •  WORK ORDER", size.width / 2, 10.5, size: 10, .white, weight: .heavy)
                pen.box(18, 28, 19, size.height - 8, Tint(0xE2574C), 0.35)
            }
            // The creases left from folding it to fit under the door.
            for fraction in [1.0 / 3, 2.0 / 3] {
                pen.box(0, size.height * fraction, size.width, size.height * fraction + 1, .ink, 0.07)
                pen.box(0, size.height * fraction + 1, size.width, size.height * fraction + 2, .white, 0.6)
            }
        }
        .shadow(color: .black.opacity(0.3), radius: 12, y: 8)
    }
}

/// Someone knocks, a note slides under the door, and it opens up to be read.
struct NeighborNoteDelivery: View {
    let note: NeighborLetter
    /// Off when rereading a note from the mailbox, which has already been delivered.
    var arrives = true
    var closeTitle = "Tuck It Away"
    let mood: (Date) -> NeighborsMood
    let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var doorIsShown = false
    @State private var knock = 0.0
    @State private var isUnderDoor = false
    @State private var visitorHasLeft = false
    @State private var isOpen = false

    private let doorHeight = 330.0
    private let gapHeight = 12.0

    var body: some View {
        ZStack {
            Color.black.opacity(isOpen ? 0.7 : doorIsShown ? 0.6 : 0)
                .ignoresSafeArea()
                .onTapGesture { if isOpen { onClose() } }
                .accessibilityHidden(true)

            if arrives, !reduceMotion {
                door
                    .offset(y: doorIsShown ? (isOpen ? 60 : 0) : 900)
                    .opacity(isOpen ? 0 : 1)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }

            if isOpen {
                letter.transition(reduceMotion ? .opacity
                                  : .scale(scale: 0.25).combined(with: .offset(y: 190)).combined(with: .opacity))
            }
        }
        .task { await deliver() }
    }

    private func deliver() async {
        guard arrives, !reduceMotion else {
            withAnimation { doorIsShown = true; isOpen = true }
            return
        }
        withAnimation(.spring(duration: 0.5, bounce: 0.15)) { doorIsShown = true }
        await pause(0.65)
        let haptic = UIImpactFeedbackGenerator(style: .rigid)
        for _ in 0..<3 {
            haptic.impactOccurred()
            withAnimation(.easeOut(duration: 0.05)) { knock = 1 }
            await pause(0.07)
            withAnimation(.spring(duration: 0.15)) { knock = 0 }
            await pause(0.13)
        }
        await pause(0.35)
        withAnimation(.timingCurve(0.15, 0.7, 0.3, 1, duration: 0.75)) { isUnderDoor = true }
        await pause(0.7)
        withAnimation(.easeIn(duration: 0.5)) { visitorHasLeft = true }
        await pause(0.35)
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        withAnimation(.spring(duration: 0.6, bounce: 0.25)) { isOpen = true }
    }

    private func pause(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }

    // MARK: The door

    private var door: some View {
        ZStack(alignment: .top) {
            // Floorboards, with light spilling in under the door.
            Canvas { context, size in
                let pen = NeighborsPen(context: context)
                pen.box(0, 0, size.width, size.height, Tint(0x9A6A48))
                for index in -6..<7 {
                    let x = size.width / 2 + Double(index) * 58
                    pen.line([p(x, 0), p(size.width / 2 + Double(index) * 88, size.height)], Tint(0x7E5338), width: 1.5)
                }
                context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: 60)),
                             with: .linearGradient(Gradient(colors: [Tint(0xFFE3A0).color.opacity(0.75), .clear]),
                                                   startPoint: .zero, endPoint: CGPoint(x: 0, y: 60)))
            }
            .frame(height: 170)
            .offset(y: doorHeight - 10)

            // The gap, and the feet of whoever is out there.
            Rectangle()
                .fill(Tint(0xFFE9B5).color)
                .frame(width: 256, height: gapHeight + 4)
                .overlay {
                    HStack(spacing: 20) {
                        if note.author == .mice {
                            ForEach(0..<4, id: \.self) { _ in
                                HStack(spacing: 3) {
                                    ForEach(0..<2, id: \.self) { _ in
                                        Capsule().fill(Tint(0xE58E9B).color).frame(width: 11, height: 8)
                                    }
                                }
                            }
                        } else {
                            ForEach(0..<2, id: \.self) { _ in
                                Capsule().fill(Tint(0x4A3040).color).frame(width: 40, height: 18)
                            }
                        }
                    }
                    .offset(x: visitorHasLeft ? 260 : 0, y: 2)
                }
                .clipped()
                .frame(maxWidth: .infinity)
                .background(.white)     // the baseboard and door frame reach the floor
                .offset(y: doorHeight - 4)

            // The folded note starts behind the door, so it emerges from the gap.
            foldedNote
                .offset(x: 6, y: isUnderDoor ? doorHeight + 42 : doorHeight - 70)
                .opacity(isOpen ? 0 : 1)

            Canvas { context, size in
                drawDoor(NeighborsPen(context: context), size)
            }
            .frame(height: doorHeight)
            .offset(x: knock * 1.5, y: knock * -2)
        }
        .frame(height: doorHeight + 160, alignment: .top)
        .clipShape(RoundedRectangle(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(.white.opacity(0.2), lineWidth: 2))
        .frame(maxWidth: 380)
        .padding(.horizontal, 20)
    }

    private var foldedNote: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(note.paperTint.color)
            .frame(width: 104, height: 54)
            .overlay(alignment: .center) {
                Text("2A").font(note.font).foregroundStyle(note.inkTint.color)
            }
            .overlay(alignment: .bottom) { Rectangle().fill(.black.opacity(0.12)).frame(height: 2) }
            .rotationEffect(.degrees(isUnderDoor ? -7 : 0))
            .shadow(color: .black.opacity(0.35), radius: 3, y: 3)
    }

    private func drawDoor(_ pen: NeighborsPen, _ size: CGSize) {
        let wall = Tint(0xF3D9B5), wood = Tint(0xE2574C), shade = Tint(0xB93F3B), light = Tint(0xF07A6C)
        let left = size.width / 2 - 128, right = size.width / 2 + 128, bottom = size.height
        pen.box(0, 0, size.width, bottom, wall)
        pen.box(0, bottom - 34, size.width, bottom, .white, 0.75)
        pen.box(left - 16, 0, right + 16, bottom, .white)
        pen.box(left - 3, 0, right + 3, bottom, Tint(0x7A2B2E))
        pen.box(left, 0, right, bottom, wood)
        // Panels.
        for (panelLeft, panelRight) in [(left + 24, size.width / 2 - 12), (size.width / 2 + 12, right - 24)] {
            for (top, base) in [(-20.0, 116.0), (142, bottom - 62)] {
                pen.box(panelLeft, top, panelRight, base, shade, radius: 5)
                pen.box(panelLeft + 4, top + 4, panelRight, base, light, radius: 4)
                pen.box(panelLeft + 4, top + 4, panelRight - 4, base - 4, wood, radius: 3)
            }
        }
        // Knob and kick plate.
        pen.oval(right - 13, 130, 9.5, 9.5, Tint(0x8A5A1E), 0.6)
        pen.oval(right - 14, 128, 9, 9, Tint(0xF6BE4B))
        pen.oval(right - 17, 125, 2.6, 2.6, .white, 0.8)
        pen.box(left + 10, bottom - 42, right - 10, bottom - 8, Tint(0xD9A441), radius: 2)
        pen.box(left + 10, bottom - 42, right - 10, bottom - 39, Tint(0xF9D98A), radius: 1)
        for x in [left + 17, right - 17] { pen.oval(x, bottom - 25, 2, 2, Tint(0x8A5A1E)) }
    }

    // MARK: The note, opened

    private var letter: some View {
        VStack(spacing: 0) {
            // Whoever wrote it peeks over the top of the page.
            TimelineView(.animation(paused: reduceMotion)) { timeline in
                Canvas { context, size in
                    drawAuthor(NeighborsPen(context: context), size, mood(timeline.date))
                }
            }
            .frame(height: 142)
            .accessibilityHidden(true)

            // Long notes and large text sizes scroll.
            ViewThatFits(in: .vertical) {
                paper
                ScrollView { paper }
            }

            Button(closeTitle, action: onClose)
                .font(.headline)
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
        }
        .frame(maxWidth: 400)
        .padding(.horizontal, 12)
    }

    private var paper: some View {
        NeighborNotePaper(note: note)
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
    }

    private func drawAuthor(_ pen: NeighborsPen, _ size: CGSize, _ mood: NeighborsMood) {
        note.author.drawPortrait(pen, size, mood)
    }
}

extension Neighbor {
    /// Draws the neighbor from the chest up, standing behind whatever is below the canvas.
    func drawPortrait(_ pen: NeighborsPen, _ size: CGSize, _ mood: NeighborsMood) {
        let middle = size.width / 2
        switch self {
        case .pruitt:
            draw(pen.at(middle, size.height + 110, scale: 2.2), mood, portrait: true)
        case .okafor:
            draw(pen.at(middle - 16, size.height + 75, scale: 2), mood, portrait: true)
            Neighbor.drawCat(pen.at(middle + 92, size.height + 18, scale: 1.8), mood)
        case .bea:
            draw(pen.at(middle, size.height + 72, scale: 2.2), mood, portrait: true)
        case .gus:
            draw(pen.at(middle, size.height + 82, scale: 2), mood, portrait: true)
        case .lupe:
            draw(pen.at(middle - 14, size.height + 88, scale: 2.1), mood, portrait: true)
        case .mice:
            let isNarrow = size.width < 230
            Neighbor.drawMice(pen.at(middle, size.height + 14, scale: isNarrow ? 2.4 : 2), mood, onlyTwo: isNarrow)
        }
    }
}
