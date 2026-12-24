import Foundation

/// Something a neighbor might write.
///
/// `{song}`, `{count}` (or `{COUNT}`), `{name}` and `{instrument}` are filled in. What `{count}`
/// means depends on the occasion: plays of a song, minutes, days in a row, days away, and so on.
/// Lines should be true whenever their occasion is, kind underneath, and never scold anyone
/// for not practicing. Students are often children, so see the tone rules in CLAUDE.md. `days` limits a line to a stage of the friendship.
nonisolated struct NeighborLine {
    let author: Neighbor
    let occasion: NeighborOccasion
    let text: String
    var days: ClosedRange<Int> = 1...100_000

    private init(_ author: Neighbor, _ occasion: NeighborOccasion, _ text: String, _ days: ClosedRange<Int> = 1...100_000) {
        (self.author, self.occasion, self.text, self.days) = (author, occasion, text, days)
    }

    /// The lines grouped by occasion, with their position in `all`.
    static let byOccasion: [NeighborOccasion: [(index: Int, line: NeighborLine, needsInstrument: Bool, needsName: Bool)]] =
        Dictionary(grouping: all.enumerated().map { index, line in
            (index: index, line: line, needsInstrument: line.text.contains("{instrument}"), needsName: line.text.contains("{name}"))
        }) { $0.line.occasion }

    static let signatures: [Neighbor: [String]] = [
        .okafor: ["Mrs. Okafor, 3B", "Mrs. Okafor & Biscuit", "Mrs. O, 3B"],
        .pruitt: ["H. Pruitt, 4A", "Mr. H. Pruitt", "H. Pruitt (upstairs)"],
        .bea: ["BEA", "BEA (2B)", "from Bea"],
        .lupe: ["Lupe, Building Super", "Lupe", "Lupe, 1B"],
        .mice: ["the mice", "the mice (4B)", "Pip, Dot, Crumb & Tiny"],
        .gus: ["Gus, 3A", "Gus the baker", "Gus"],
    ]

    // Mr. Pruitt's three stages.
    private static let grumpy = 1...14
    private static let thawing = 15...49
    private static let fan = 50...100_000

    static let all: [NeighborLine] = [

        // MARK: Welcome and introductions
        .init(.okafor, .welcome, "Welcome to Clef Court! This building loves music, and Biscuit loves it most of all. Play whenever you like."),
        .init(.okafor, .welcomeToRegular, "Hello from 3B! Your music has cheered up the whole building for {count} days of practice now. Biscuit and I wanted to say thank you. Please carry on!"),
        .init(.bea, .moveIn, "HI!!! we just moved in next door. i am six and a half. i have drums (they are pots). do you want to be in a band? check one\n\nYES     YES"),
        .init(.lupe, .moveIn, "NOTICE TO ALL TENANTS\n\nI'm Lupe, the new super. Leaks, squeaks, stuck windows: call me. Music coming out of 2A is not a repair issue. I checked. It's supposed to do that."),
        .init(.mice, .moveIn, "hello! we are the mice.\n\nthere are four of us, and we play very small instruments. may we join in?"),
        .init(.gus, .moveIn, "New guy in 3A here. I bake nights and sleep days, so I expected to hate living near a musician. Turns out I sleep better. Bread's on your mat."),

        // MARK: First day
        .init(.okafor, .firstDay, "Was that you? Biscuit's ears went straight up and I dropped a stitch. More, please."),
        .init(.pruitt, .firstDay, "To whom it may concern:\n\nThere appears to be music in the building. I have made a note of it.\n\nThis is the note."),

        // MARK: Days of practice
        .init(.okafor, .milestone, "{count} days of practice! I have been keeping count on the kitchen calendar. The calendar is very proud, and so am I."),
        .init(.pruitt, .milestone, "I am told this was your day number {count}.\n\nI have been keeping a tally of complaints. It is considerably shorter than {count}.", 15...149),
        .init(.pruitt, .milestone, "{count} days.\n\nI took down the sign for an hour. Only to dust it.", fan),
        .init(.bea, .milestone, "{COUNT} DAYS!!!!! thats more than all my fingers and all my moms fingers"),
        .init(.lupe, .milestone, "Building maintenance log: {count} days of practice in 2A. Zero breakdowns. Best-running thing in the place, and I'm including the boiler."),
        .init(.gus, .milestone, "{count} days! I made a cake with the number on it. Then I ate the number to make sure it was safe. Rest is yours."),
        .init(.mice, .milestone, "{count} days of practice!\n\nwe baked you a crumb. it is one of the big ones."),

        // MARK: Days in a row
        .init(.okafor, .streak, "{count} days in a row! I told my sister, and she clapped so loudly I had to hold the phone away."),
        .init(.okafor, .streak, "That makes {count} days running. Biscuit now naps on your schedule instead of mine."),
        .init(.pruitt, .streak, "{COUNT} consecutive days.\n\nI had planned to complain on day two, but I admire consistency.", grumpy),
        .init(.pruitt, .streak, "{count} days in a row.\n\nI have set my clock by you. The clock was wrong.", 15...100_000),
        .init(.bea, .streak, "{count} days in a ROW?? i brushed my teeth {count} days in a row once but only becuase mom was looking"),
        .init(.bea, .streak, "you did {count} days!!! i am drawing you a medal. the shark is giving you the medal"),
        .init(.lupe, .streak, "{count} days straight. I wish the elevator had your work ethic. We don't have an elevator. That's how bad its work ethic is."),
        .init(.gus, .streak, "{count} days in a row is how you get good at bread, too. The first ones are lumpy. Nobody talks about the lumpy ones. I'm proud of the lumpy ones."),
        .init(.mice, .streak, "{count} days in a row!\n\nwe danced on the cheese board. in socks."),

        // MARK: A song reaches a number of plays
        .init(.okafor, .songMilestone, "Do you know that was your play number {count} of {song}? I have started to hum it at the market. The man who sells tomatoes hums it now too."),
        .init(.okafor, .songMilestone, "{song}, {count} times! Biscuit has started requesting it. She sits by the vent and waits."),
        .init(.pruitt, .songMilestone, "By my count, {song} has now been played {count} times.\n\nI was not counting. The number simply came to me.", grumpy),
        .init(.pruitt, .songMilestone, "{song}. {COUNT} times.\n\nThe most recent was my favorite. Do not let it go to your head.", 1...49),
        .init(.pruitt, .songMilestone, "I caught myself whistling {song} in the stairwell.\n\n{count} plays will do that to a person. I hold you responsible.", 15...100_000),
        .init(.bea, .songMilestone, "you played {song} {count} TIMES. i no the whole thing on pots now"),
        .init(.bea, .songMilestone, "{count} times!! do you get a prize?? you shoud get a prize. here is a sticker (its on the back)"),
        .init(.lupe, .songMilestone, "{song} hit {count} plays. The pipes know it by heart. The third-floor radiator does a decent harmony."),
        .init(.gus, .songMilestone, "{count} plays of {song}. I named a sourdough after it. Good structure, nice crust, holds up under pressure."),
        .init(.mice, .songMilestone, "{song}, {count} times!\n\nnow all four of us know our parts. even Crumb."),

        // MARK: Back after a while
        .init(.okafor, .comeback, "There you are! Biscuit ran to the wall the moment you started. I pretended not to, but I was right behind her."),
        .init(.okafor, .comeback, "Oh, it is good to hear you again. The building has been holding its breath."),
        .init(.pruitt, .comeback, "I see the music has resumed.\n\nI had grown used to the silence. I did not care for it.", 1...100_000),
        .init(.pruitt, .comeback, "After {count} days, music.\n\nMy cactus has perked up. I report this without comment."),
        .init(.bea, .comeback, "YOU CAME BACK!!! i thot maybe you were on the moon. were you on the moon?"),
        .init(.lupe, .comeback, "Hey, you're back. I'd already gone and checked the pipes, thinking something was blocked. Nope. Just missing you."),
        .init(.gus, .comeback, "You're back! Dough rests too, you know. Comes out better for it."),
        .init(.mice, .comeback, "you're back!\n\nwe dusted off the violins. it took one sneeze."),

        // MARK: Nobody has played for a few days
        .init(.okafor, .quiet, "No music for a few days, so I am leaving soup. No reason. Everyone needs a rest, and everyone needs soup."),
        .init(.okafor, .quiet, "Biscuit has been sitting by the vent. No hurry. She is very patient, and she sends her regards."),
        .init(.pruitt, .quiet, "It has been quiet for {count} days.\n\nI am NOT complaining.\n\nI am merely asking if everything is all right."),
        .init(.pruitt, .quiet, "{count} days of perfect silence.\n\nIt is exactly what I always asked for. I find I have nothing to write to you about."),
        .init(.bea, .quiet, "are you on vacation? if you see a shark tell him i said hi"),
        .init(.bea, .quiet, "i played a concert for you on the pots so it woudnt be too quiet. you are welcome"),
        .init(.lupe, .quiet, "Quiet week. Good time to oil the hinges. The building's ready whenever you are. No rush."),
        .init(.gus, .quiet, "Heard nothing for a bit, so I figured you're resting. Good. Resting is half of baking. Rolls are on the mat."),
        .init(.mice, .quiet, "we are learning some quiet songs.\n\nno hurry. we are saving you the comfy thimble."),

        // MARK: A new song
        .init(.okafor, .newSong, "A new one! {song}, is it? I turned off the radio so I could meet it properly."),
        .init(.okafor, .newSong, "I did not recognize {song}, and I recognize everything. Wonderful. Play it again until I do."),
        .init(.pruitt, .newSong, "I notice a new piece has been introduced. {song}.\n\nNobody consulted me.", 1...49),
        .init(.pruitt, .newSong, "{song} is new.\n\nI had only just made peace with the others.", 5...100_000),
        .init(.pruitt, .newSong, "Regarding {song}: a promising start.\n\nPlease do not tell the cactus I said so.", 15...100_000),
        .init(.bea, .newSong, "NEW SONG NEW SONG. what is it called. is it called {song}? i gessed!!!"),
        .init(.bea, .newSong, "is {song} about a shark. it sounds like it coud be"),
        .init(.lupe, .newSong, "New tune today: {song}. I stopped sweeping to listen, so if the third step is dusty, that's on you."),
        .init(.gus, .newSong, "{song}, huh? First batch is always a bit wobbly. Give it a week in the oven. It's going to be a good one."),
        .init(.mice, .newSong, "{song} is a new one!\n\nwe are copying it out for mice. it is the same, but smaller."),

        // MARK: The same song many times in a day
        .init(.okafor, .manyPlays, "{song}, {count} times in one day! That is how my mother learned to make jollof. Same pot, over and over, until the pot gave up and it was perfect."),
        .init(.okafor, .manyPlays, "By your last {song} of the day, Biscuit was nodding along. I have a witness. The witness is Biscuit."),
        .init(.pruitt, .manyPlays, "To whom it may concern:\n\nI counted {count} performances of {song} today. {COUNT}.\n\nThe most recent was my favorite. Do not let it go to your head.", grumpy),
        .init(.pruitt, .manyPlays, "{song}, {count} times.\n\nIt gets better every time. This makes it very hard to complain.", 10...100_000),
        .init(.bea, .manyPlays, "you did {song} {count} TIMES TODAY. you must REALLY like it. me too"),
        .init(.lupe, .manyPlays, "Heard {song} {count} times today. When I fix a tap I tighten it once and hope. You've got the better method."),
        .init(.gus, .manyPlays, "{count} rounds of {song}! I matched you, loaf for loaf. I have {count} loaves. Please take some."),
        .init(.mice, .manyPlays, "{count} times!\n\nwe ran out of buttons to count with."),

        // MARK: A song that hasn't been played in a month or more
        .init(.okafor, .oldFriend, "{song}! I have not heard that one in ages. It was like bumping into an old friend at the bus stop."),
        .init(.pruitt, .oldFriend, "{song} has returned after {count} days.\n\nI had wondered where it went. Not aloud."),
        .init(.bea, .oldFriend, "you played {song}!!! i REMEMBER that one from when i was little"),
        .init(.lupe, .oldFriend, "{song} again after all this time. Like finding a good screwdriver behind the boiler. Still works great."),
        .init(.gus, .oldFriend, "{song}! It's been a while. Some recipes you just have to come back to."),
        .init(.mice, .oldFriend, "you played {song}!\n\nwe had to find our old sheet music. it was under the cheese."),

        // MARK: A long day
        .init(.okafor, .longDay, "{count} minutes! I let my tea go cold and did not mind one bit."),
        .init(.okafor, .longDay, "I burned the rice because I stopped to listen. Worth it."),
        .init(.pruitt, .longDay, "{count} minutes.\n\nI finished the newspaper, the crossword, and the instructions for my clock. Then I just sat here. Listening is a strong word.", 1...100_000),
        .init(.pruitt, .longDay, "You practiced for {count} minutes.\n\nI moved my chair nearer the music. For my back.", 15...100_000),
        .init(.bea, .longDay, "you played for SO LONG. i got a snack and you were still playing and then i got another snack"),
        .init(.lupe, .longDay, "{count} minutes today. I swept the front steps in time. Cleanest they've ever been."),
        .init(.gus, .longDay, "{count} minutes. That's a full bake, start to finish. You ought to come with an oven timer."),
        .init(.mice, .longDay, "{count} minutes! in mouse time that is a whole festival.\n\nwe packed a picnic."),

        // MARK: A short day
        .init(.okafor, .shortDay, "Just a little music today, like a square of chocolate. Exactly enough."),
        .init(.pruitt, .shortDay, "Brief today.\n\nI had only just sat down. I had my slippers on and everything.", 5...100_000),
        .init(.pruitt, .shortDay, "Your practice was short today.\n\nI have no complaints. I am as surprised as you are.", 1...49),
        .init(.bea, .shortDay, "that was a mini one!! mini ones count. mom says a bath counts even if its fast"),
        .init(.lupe, .shortDay, "Quick one today. Little bit of oil every day beats a whole can once a year. That's true of hinges too."),
        .init(.gus, .shortDay, "Short and sweet, like a good cookie. Showing up is most of the recipe."),
        .init(.mice, .shortDay, "a short one today!\n\nwe like short things. we are short things."),

        // MARK: In the evening
        .init(.okafor, .late, "Evening music is my favorite kind. I turned the lamp down and Biscuit turned herself into a circle."),
        .init(.pruitt, .late, "It was after eight o'clock.\n\nI was going to knock on the ceiling, but it had such a nice ending.", 1...100_000),
        .init(.pruitt, .late, "Regarding this evening's music:\n\nI fell asleep in my chair. That is the highest review I give.", 15...100_000),
        .init(.bea, .late, "your music was my bedtime song!!! i drumd very quiet on my pillow"),
        .init(.lupe, .late, "Played late tonight. The street lamp out front flickered in time. I'm leaving it that way."),
        .init(.gus, .late, "You were winding down right as I was heading to work. Whistled your tune the whole way. The bagels loved it."),
        .init(.mice, .late, "an evening concert!\n\nwe wore our pajamas and our bow ties."),

        // MARK: Early in the morning
        .init(.okafor, .early, "Music before breakfast! I felt like a queen in a film. I put on earrings to eat my toast."),
        .init(.pruitt, .early, "It was not yet eight in the morning.\n\nI was already awake. I want that on the record. But still.", 1...49),
        .init(.pruitt, .early, "You played before eight.\n\nI have decided it is better than my alarm clock. The alarm clock has been informed.", 20...100_000),
        .init(.bea, .early, "you woke up EARLYER THAN ME. nobody does that. are you a rooster"),
        .init(.lupe, .early, "Up before the garbage truck! The whole block sounds better at that hour."),
        .init(.gus, .early, "Got home from the bakery just as you started. Fell asleep with my hat on, smiling."),

        // MARK: Something was recorded
        .init(.okafor, .recording, "A recording! Biscuit and I were quiet as mice. The mice were not.", (Neighbor.mice.arrival + 1)...100_000),
        .init(.pruitt, .recording, "If you were making a recording, I apologize for the cough at the end.\n\nI apologize for nothing else."),
        .init(.bea, .recording, "did you RECORD it?? if you hear banging that was me. put my name on it"),
        .init(.lupe, .recording, "Heard there was a recording today, so I told the boiler to keep it down. It did its best."),
        .init(.gus, .recording, "Heard you made a recording today. I'll take a copy. The dough and I need something new."),
        .init(.mice, .recording, "you made a recording!\n\nif there is a squeak in it, that was Pip. sorry."),

        // MARK: Many different songs in a day
        .init(.okafor, .variety, "{count} different pieces today! It was like a dinner party where every guest is interesting."),
        .init(.pruitt, .variety, "{count} different pieces in one day.\n\nI had begun to form an opinion on each when the next arrived. Kindly pause for reviews."),
        .init(.bea, .variety, "you know SO many songs. i know 3. one is just a noise"),
        .init(.lupe, .variety, "{count} different songs. That's a full toolbox."),
        .init(.gus, .variety, "{count} songs in one go? That's not practice, that's a pastry case."),
        .init(.mice, .variety, "{count} songs in one day!\n\nwe used up all the tiny sheet music."),

        // MARK: About a song
        .init(.okafor, .song, "I heard {song} while I was watering the plants. The fern has a new leaf. I am giving you half the credit."),
        .init(.okafor, .song, "Biscuit walked across the piano book on my shelf during {song}. She has never shown interest in reading before."),
        .init(.okafor, .song, "I hummed {song} to my sister on the phone. She asked for the second verse."),
        .init(.okafor, .song, "{song} was lovely today. There is one part where I always stop stirring. You know the part."),
        .init(.pruitt, .song, "Regarding {song}:\n\nI had planned to dislike it. The plan has failed.", grumpy),
        .init(.pruitt, .song, "My foot was not tapping during {song}.\n\nI had a cramp.", 1...49),
        .init(.pruitt, .song, "I have reviewed {song} for irregularities.\n\nI found one very nice bit near the middle.", thawing),
        .init(.pruitt, .song, "Someone asked me on the stairs who plays {song}.\n\nI said, \"My neighbor.\" It came out rather proudly. I have since recovered.", fan),
        .init(.pruitt, .song, "I hummed {song} to the cactus.\n\nIt has bloomed. You may draw your own conclusions.", fan),
        .init(.bea, .song, "i made up words for {song}. they are\n\nSHARK SHARK SHARK\nBIG SHARK\n(repeet)"),
        .init(.bea, .song, "i did a dance to {song} and fell off the bed. im fine. it was a GOOD dance"),
        .init(.bea, .song, "can you play {song} at my birthday. it is in a long time but i am asking now"),
        .init(.lupe, .song, "Fixed the squeaky banister during {song}. It was squeaking in the wrong key anyway."),
        .init(.lupe, .song, "Mail carrier stood in the lobby through all of {song}. If your letters are late, now you know why."),
        .init(.lupe, .song, "{song} comes through the pipes beautifully. Best-sounding plumbing in town."),
        .init(.gus, .song, "{song} has the perfect tempo for kneading. My arms are tired and it's your fault. Thank you."),
        .init(.gus, .song, "Had a dream set to {song}. I was a croissant. Ten out of ten."),
        .init(.gus, .song, "I was going to nap through {song}. I did not nap through {song}."),
        .init(.mice, .song, "we played {song} at a wedding.\n\nthere was cheese. everyone cried."),
        .init(.mice, .song, "we danced to {song} on the windowsill.\n\nDot did a twirl."),
        .init(.mice, .song, "{song} sounds very good on a cello made from a walnut.\n\nwe checked."),

        // MARK: Any day
        .init(.okafor, .everyday, "I made too much stew again. The whole building is having stew. Your music made it taste better."),
        .init(.okafor, .everyday, "When you play, Biscuit sits with her back to me, facing the wall. I have been replaced, and I approve of my replacement."),
        .init(.okafor, .everyday, "I told the ladies at the salon that my building has its own musician. They are very jealous."),
        .init(.okafor, .everyday, "{name}, my dear, whatever you did differently today, do it again."),
        .init(.okafor, .everyday, "I knitted four rows in time with you today. The scarf now has rhythm. It is also slightly crooked."),
        .init(.pruitt, .everyday, "I wish to report a disturbance.\n\nI was disturbed to find I had stopped reading.", grumpy),
        .init(.pruitt, .everyday, "Kindly note that my sign says QUIET PLEASE.\n\nIt does not say SILENCE. There is some room for discussion.", grumpy),
        .init(.pruitt, .everyday, "I have written to The Daily Sigh about the noise.\n\nThey printed it under \"Good News.\" I am appealing.", 5...49),
        .init(.pruitt, .everyday, "I banged on the floor with my broom today.\n\nIt was meant as applause. I am out of practice.", 15...100_000),
        .init(.pruitt, .everyday, "I had earplugs delivered.\n\nI have used them to level a wobbly table.", 15...100_000),
        .init(.pruitt, .everyday, "I have moved my chair nearer the music.\n\nFor my back.", thawing),
        .init(.pruitt, .everyday, "Dear {name},\n\nI used to begin these \"To whom it may concern.\" I thought you should know that I have stopped.", fan),
        .init(.pruitt, .everyday, "If anyone in this building complains about you, send them to me.\n\nI have considerable experience with complaints.", fan),
        .init(.bea, .everyday, "HI!!! i herd you practising so i played TOO. on the pots. mom says we are a band now"),
        .init(.bea, .everyday, "do you no any songs about SHARKS"),
        .init(.bea, .everyday, "my tooth came out while you were playing!!! the tooth fairy is going to say what is that nice music"),
        .init(.bea, .everyday, "band rules\n1. be loud\n2. be nice\n3. snacks"),
        .init(.bea, .everyday, "i asked mom for a {instrument}. she said we will see. that means YES"),
        .init(.bea, .everyday, "biscuit came to my house and lisened with me. she sat in the big pot"),
        .init(.lupe, .everyday, "Somebody drew a shark on the lobby wall with an instrument. I'm calling it a mural."),
        .init(.lupe, .everyday, "Tenant survey results: one complaint about noise, withdrawn. Same tenant then asked what time you usually play."),
        .init(.lupe, .everyday, "Your door doesn't squeak, your window doesn't stick, and your {instrument} sounds great. Dream tenant."),
        .init(.lupe, .everyday, "Put a chair out front for people who stop to listen. Had to put out a second one."),
        .init(.lupe, .everyday, "Caught Pruitt tapping his foot in the lobby. He says he was testing the floor."),
        .init(.gus, .everyday, "Bread and practice are a lot alike. A little work every day, and then something wonderful."),
        .init(.gus, .everyday, "My dough rises faster on the wall we share. Not science. Just true."),
        .init(.gus, .everyday, "Left a baguette on your mat. If it has a bite in it, that was the cat."),
        .init(.gus, .everyday, "Told the whole night crew about the {instrument} next door. They want to know if you do weddings, birthdays, or bakeries."),
        .init(.mice, .everyday, "please tell Biscuit we are not home."),
        .init(.mice, .everyday, "Mr. Pruitt dropped a cracker by our door.\n\nhe says it was an accident. it was on a plate."),
        .init(.mice, .everyday, "Bea came to our band practice.\n\nshe is very loud. we love her."),
        .init(.mice, .everyday, "thank you for the music!\n\nwe left you a button. it is our best one."),
        .init(.mice, .everyday, "Tiny is the biggest of us.\n\nwe named him before we knew."),
        .init(.mice, .everyday, "Gus leaves crumbs out on purpose.\n\nwe wrote him a thank-you song.", (Neighbor.gus.arrival + 1)...100_000),
        .init(.lupe, .everyday, "4B is still listed as vacant. Vacant apartments don't usually have a string section. I'm not updating the paperwork.", (Neighbor.mice.arrival + 1)...100_000),
    ]
}
