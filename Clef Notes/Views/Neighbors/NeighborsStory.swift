import Foundation

/// Everyone who can live at Clef Court.
nonisolated enum Neighbor: String, CaseIterable, Identifiable, Codable, Hashable {
    case okafor, pruitt, bea, lupe, mice, gus

    var id: String { rawValue }

    var name: String {
        switch self {
        case .okafor: "Mrs. Okafor"
        case .pruitt: "Mr. Pruitt"
        case .bea: "Bea"
        case .lupe: "Lupe"
        case .mice: "The Mice"
        case .gus: "Gus"
        }
    }

    /// Lupe looks after the building, so she's usually out front.
    var apartment: String {
        switch self {
        case .okafor: "3B"
        case .pruitt: "4A"
        case .bea: "2B"
        case .lupe: "1B"
        case .mice: "4B"
        case .gus: "3A"
        }
    }

    /// Days of practice before they move in.
    var arrival: Int {
        switch self {
        case .okafor, .pruitt: 0
        case .bea: 5
        case .lupe: 15
        case .mice: 30
        case .gus: 45
        }
    }

    static func residents(afterDays days: Int) -> Set<Neighbor> {
        Set(allCases.filter { $0.arrival <= days })
    }

    var about: String {
        switch self {
        case .okafor: "Knits, cooks and hums. Shares her armchair with Biscuit, who has strong opinions about minuets."
        case .pruitt: "Reads The Daily Sigh cover to cover. Owns one cactus, one clock, and one sign asking for quiet."
        case .bea: "Six and a half. Plays the pots. Currently missing a tooth and extremely proud of it."
        case .lupe: "Keeps the boiler running and the steps swept. Says you can tell everything about a building by its pipes."
        case .mice: "Pip, Dot, Crumb and Tiny, a very small string quartet. Officially, 4B is vacant."
        case .gus: "Bakes all night and naps all day. Names every loaf."
        }
    }

    /// How they feel about the music, which warms up the longer they've lived here.
    func mood(afterDays days: Int) -> String {
        let known = days - arrival
        let stage = known < 15 ? 0 : known < 50 ? 1 : 2
        return switch self {
        case .okafor: ["Already humming along", "Leaves her door open to listen", "Tells everyone she knew you first"][stage]
        case .pruitt: ["Officially annoyed", "Suspiciously tolerant", "Secretly your biggest fan"][stage]
        case .bea: ["Wants to be in your band", "Is in your band", "Is planning the world tour"][stage]
        case .lupe: ["Sweeping in time", "Takes her break when you play", "Whistles your songs on the job"][stage]
        case .mice: ["Tuning up to join in", "Learning all your songs", "On tour, playing your songs"][stage]
        case .gus: ["Waking up to it", "Kneads to the beat", "Has named a loaf after you"][stage]
        }
    }
}

/// One day of practice, reduced to what can be heard through a wall.
nonisolated struct PracticeDiaryDay: Equatable {
    struct Song: Equatable {
        /// Tells apart two songs with the same title.
        let id: String
        let title: String
        let count: Int
    }

    /// The start of the day.
    let date: Date
    var minutes = 0
    /// When a session started, if known.
    var hours: [Int] = []
    var songs: [Song] = []
    var hasRecording = false
}

/// A note that was slipped under the door.
nonisolated struct NeighborLetter: Identifiable, Codable, Equatable {
    /// The same on every device: what the note is about and its day.
    let id: String
    let date: Date
    let author: Neighbor
    let text: String
    let signature: String
}

/// What a note can be about.
nonisolated enum NeighborOccasion: String, CaseIterable {
    // Always mentioned.
    case firstDay, milestone, streak, songMilestone, comeback
    // Mentioned some of the time.
    case newSong, manyPlays, oldFriend, longDay, shortDay, late, early, recording, variety
    // Whenever nothing else stands out.
    case song, everyday
    // Not about a day of practice.
    case quiet, moveIn, welcome, welcomeToRegular
}

/// Works out the notes from a student's practice history.
///
/// Nothing is stored: the same history always gives the same notes, so everyone a student is
/// shared with sees the same building without any extra data in iCloud. It reads the whole
/// history, so run it off the main thread.
nonisolated struct NeighborsStory {
    let days: [PracticeDiaryDay]
    let seed: String
    var name = ""
    var instrument: String?
    var calendar = Calendar.current

    /// A line isn't used again until this many other notes have been written.
    private static let cooldown = 40
    private static let dayMilestones: Set = [25, 50, 100, 150, 200, 250, 300, 365, 500, 750, 1000]
    private static let streaks: Set = [3, 7, 14, 21, 30, 50, 75, 100, 150, 200, 300, 365]
    private static let songMilestones = [10, 25, 50, 100, 250, 500, 1000]
    /// Someone writes to ask after you once it has been this quiet.
    static let quietDays = 4

    /// Everything written up to `today`, oldest first.
    func letters(today: Date) -> [NeighborLetter] {
        let today = calendar.startOfDay(for: today)
        let days = days.filter { $0.date <= today }.sorted { $0.date < $1.date }
        var letters: [NeighborLetter] = []
        var memory = Memory()
        var playCounts: [String: Int] = [:]
        var lastPlayed: [String: Date] = [:]
        var streak = 0

        for (index, day) in days.enumerated() {
            let number = index + 1
            let dayKey = key(day.date)
            let gap = index == 0 ? 0 : distance(days[index - 1].date, day.date)
            streak = gap == 1 ? streak + 1 : 1

            var facts: [NeighborOccasion: Facts] = [.everyday: Facts()]
            if number == 1 { facts[.firstDay] = Facts() }
            if Self.dayMilestones.contains(number) { facts[.milestone] = Facts(count: number) }
            if Self.streaks.contains(streak) { facts[.streak] = Facts(count: streak) }
            if gap > Self.quietDays { facts[.comeback] = Facts(count: gap) }
            if day.minutes >= 45 { facts[.longDay] = Facts(count: day.minutes) }
            if (1..<10).contains(day.minutes) { facts[.shortDay] = Facts() }
            if day.hours.contains(where: { $0 >= 20 }) { facts[.late] = Facts() }
            if day.hours.contains(where: { (4..<8).contains($0) }) { facts[.early] = Facts() }
            if day.hasRecording { facts[.recording] = Facts() }
            if day.songs.count >= 5 { facts[.variety] = Facts(count: day.songs.count) }

            // Sorted, so the choice doesn't depend on the order they were fetched in.
            let songs = day.songs.filter { !$0.title.isEmpty && $0.count > 0 }.sorted { ($0.title, $0.id) < ($1.title, $1.id) }
            var highest = 0
            for song in songs {
                let before = playCounts[song.id, default: 0]
                let after = before + song.count
                if let reached = Self.songMilestones.last(where: { before < $0 && after >= $0 }), reached > highest {
                    highest = reached
                    facts[.songMilestone] = Facts(song: song.title, count: reached)
                }
                if before == 0 { facts[.newSong] = Facts(song: song.title) }
                if let last = lastPlayed[song.id], distance(last, day.date) >= 30 {
                    facts[.oldFriend] = Facts(song: song.title, count: distance(last, day.date))
                }
                playCounts[song.id] = after
                lastPlayed[song.id] = day.date
            }
            if let most = songs.max(by: { $0.count < $1.count }), most.count >= 8 {
                facts[.manyPlays] = Facts(song: most.title, count: most.count)
            }
            if !songs.isEmpty {
                facts[.song] = Facts(song: songs[pick(songs.count, "song", dayKey)].title)
            }

            if let letter = write("day-\(dayKey)", on: day.date, dayKey, number: number, about: order(facts, on: dayKey), facts, &memory) {
                letters.append(letter)
            }
            for neighbor in Neighbor.allCases where neighbor.arrival == number {
                if let letter = introduction(from: neighbor, on: day.date, dayKey) { letters.append(letter) }
            }

            // A quiet spell after this day, whether or not it's over.
            let next = index + 1 < days.count ? days[index + 1].date : calendar.date(byAdding: .day, value: 1, to: today)!
            if distance(day.date, next) > Self.quietDays, number > 1,
               let date = calendar.date(byAdding: .day, value: Self.quietDays, to: day.date) {
                let facts = [NeighborOccasion.quiet: Facts(count: Self.quietDays - 1)]
                let quietKey = key(date)
                if let letter = write("quiet-\(quietKey)", on: date, quietKey, number: number, about: [.quiet], facts, &memory) {
                    letters.append(letter)
                }
            }
        }
        return letters
    }

    /// The first note anyone gets. It acknowledges practice from before they met the neighbors.
    func welcome(on date: Date) -> NeighborLetter {
        let date = calendar.startOfDay(for: date)
        let earlier = days.filter { $0.date < date }.count
        let occasion: NeighborOccasion = earlier >= 5 ? .welcomeToRegular : .welcome
        let line = NeighborLine.byOccasion[occasion]![0].line
        return letter("welcome", on: date, key(date), line, Facts(count: earlier))
    }

    // MARK: Choosing what to say

    private struct Facts {
        var song: String?
        var count = 0
    }

    private struct Memory {
        var written = 0
        var lastUsed: [Int: Int] = [:]
        var lastAuthor: Neighbor?
    }

    /// The day's occasions, from the one most worth writing about to the least.
    private func order(_ facts: [NeighborOccasion: Facts], on dayKey: String) -> [NeighborOccasion] {
        let always: [NeighborOccasion] = [.firstDay, .milestone, .streak, .songMilestone, .comeback]
        let sometimes: [NeighborOccasion] = [.newSong, .manyPlays, .oldFriend, .longDay, .shortDay, .late, .early, .recording, .variety]
        var notable = sometimes.filter { facts[$0] != nil }
        if !notable.isEmpty {
            let first = pick(notable.count, "occasion", dayKey)
            notable = Array(notable[first...] + notable[..<first])
        }
        let ordinary: [NeighborOccasion] = pick(5, "ordinary", dayKey) < 3 ? [.song, .everyday] : [.everyday, .song]
        let isOrdinaryDay = pick(10, "notable", dayKey) >= 7
        return (always + (isOrdinaryDay ? ordinary + notable : notable + ordinary)).filter { facts[$0] != nil }
    }

    private func write(_ id: String, on date: Date, _ dayKey: String, number: Int, about occasions: [NeighborOccasion],
                       _ facts: [NeighborOccasion: Facts], _ memory: inout Memory) -> NeighborLetter? {
        // Someone who arrives today introduces themselves instead.
        let residents = Neighbor.residents(afterDays: number - 1)

        func candidates(_ occasion: NeighborOccasion) -> [Int] {
            (NeighborLine.byOccasion[occasion] ?? []).filter { entry in
                residents.contains(entry.line.author) && entry.line.days.contains(number)
                    && !(entry.needsInstrument && instrument == nil) && !(entry.needsName && name.isEmpty)
            }.map(\.index)
        }
        func isFresh(_ index: Int) -> Bool {
            memory.lastUsed[index].map { memory.written - $0 >= Self.cooldown } ?? true
        }

        var chosen: (index: Int, occasion: NeighborOccasion)?
        for occasion in occasions {
            var fresh = candidates(occasion).filter(isFresh)
            // Take turns, unless only one neighbor has something to say.
            let others = fresh.filter { NeighborLine.all[$0].author != memory.lastAuthor }
            if !others.isEmpty { fresh = others }
            if !fresh.isEmpty {
                chosen = (fresh[pick(fresh.count, "line", dayKey)], occasion)
                break
            }
        }
        // Nobody needs to hear the same "we miss you" twice.
        if chosen == nil, occasions != [.quiet] {
            // Everything has been said lately, so say what was said longest ago.
            chosen = occasions.flatMap { occasion in candidates(occasion).map { ($0, occasion) } }
                .min { (memory.lastUsed[$0.0] ?? -1, $0.0) < (memory.lastUsed[$1.0] ?? -1, $1.0) }
        }
        guard let chosen else { return nil }

        let line = NeighborLine.all[chosen.index]
        memory.lastUsed[chosen.index] = memory.written
        memory.lastAuthor = line.author
        memory.written += 1
        return letter(id, on: date, dayKey, line, facts[chosen.occasion] ?? Facts())
    }

    private func introduction(from neighbor: Neighbor, on date: Date, _ dayKey: String) -> NeighborLetter? {
        NeighborLine.byOccasion[.moveIn]?.first { $0.line.author == neighbor }
            .map { letter("moved-in-\(neighbor.rawValue)", on: date, dayKey, $0.line, Facts()) }
    }

    private func letter(_ id: String, on date: Date, _ dayKey: String, _ line: NeighborLine, _ facts: Facts) -> NeighborLetter {
        // The song goes in last: its title is the user's text and could contain anything.
        // Bea and the mice don't bother with capital letters.
        let startsWithCapitals = line.author != .bea && line.author != .mice
        let template = !startsWithCapitals ? line.text : line.text.replacingOccurrences(
            of: #"(^|\n|[.!?] )\{count\}"#, with: "$1{Count}", options: .regularExpression)
        let text = template
            .replacingOccurrences(of: "{Count}", with: Self.words(facts.count).capitalized)
            .replacingOccurrences(of: "{count}", with: Self.words(facts.count))
            .replacingOccurrences(of: "{COUNT}", with: Self.words(facts.count).uppercased())
            .replacingOccurrences(of: "{instrument}", with: instrument ?? "music")
            .replacingOccurrences(of: "{name}", with: name)
            .replacingOccurrences(of: "{song}", with: facts.song ?? "that song")
        let signatures = NeighborLine.signatures[line.author] ?? [line.author.name]
        return NeighborLetter(id: id, date: date, author: line.author, text: text,
                              signature: signatures[pick(signatures.count, "signature", dayKey)])
    }

    static func words(_ number: Int) -> String {
        let words = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]
        return words.indices.contains(number) ? words[number] : "\(number)"
    }

    // MARK: Dates and chance

    private func distance(_ start: Date, _ end: Date) -> Int {
        calendar.dateComponents([.day], from: start, to: end).day ?? 0
    }

    private func key(_ date: Date) -> String {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let parts = gregorian.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// A number below `limit` that looks random but is the same on every device. Swift's own
    /// `hashValue` changes with every launch.
    private func pick(_ limit: Int, _ purpose: String, _ dayKey: String) -> Int {
        Int(Self.hash("\(seed)|\(purpose)|\(dayKey)") % UInt64(max(1, limit)))
    }

    static func hash(_ string: String) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in string.utf8 { hash = (hash ^ UInt64(byte)) &* 0x100_0000_01b3 }
        // Mixes the bits, since similar strings otherwise give similar results.
        hash = (hash ^ (hash >> 30)) &* 0xbf58_476d_1ce4_e5b9
        hash = (hash ^ (hash >> 27)) &* 0x94d0_49bb_1331_11eb
        return hash ^ (hash >> 31)
    }
}
