import Testing
@testable import PirxCore

@Suite struct WakePhraseTests {
    @Test("The request follows the phrase, however it was written", arguments: [
        ("Hey Pirx, open Safari.", "open Safari."), ("hey pirx click the share button", "click the share button"),
        ("Okay, Pirx. Scroll down.", "Scroll down."), ("Um, hey Pirx, type Dear John,", "type Dear John,"),
        ("Hey Pirks, open Notes", "open Notes"),
        ("Okay pix, scroll down.", "scroll down."),
        ("They Pirx, open Mail", "open Mail"), ("A Pirx, 7 plus 2", "7 plus 2"),
        ("Hey Pirx.", ""), ("Hey Pirx!", ""),
    ])
    func heard(text: String, rest: String) {
        #expect(afterWakePhrase(text) == rest)
    }

    @Test("Talk is not a call", arguments: [
        "Open Safari.", "I watched Pirx last night.", "Hey, stay calm, open the window.", "Hey Siri, call mom.",
        "The sky falls dark in winter.", "Hey, Scott, falling again?", "Hey Sky, call Mom.", "Hey guys, call me later.",
        "They say the sky is falling.", "Okay so I will open the door.", "Hey", "", "Okay.", "Hey small talk", "Hey pick up the phone", "Hey pink is nice",
        "Pirx, open Safari.",
    ])
    func talk(text: String) {
        #expect(afterWakePhrase(text) == nil)
    }

    @Test("The name alone counts only when that is on, and only at the start")
    func nameAlone() {
        #expect(afterWakePhrase("Pirx, open Safari.", nameAlone: true) == "open Safari.")
        #expect(afterWakePhrase("Pirks, what time is it?", nameAlone: true) == "what time is it?")
        #expect(afterWakePhrase("I like Pirx.", nameAlone: true) == nil)
        #expect(afterWakePhrase("Sky falls early", nameAlone: true) == nil)
    }
}
