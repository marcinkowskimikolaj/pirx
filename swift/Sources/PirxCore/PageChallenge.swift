import Foundation

/// A page that wants to know whether a person is there, or that has had enough of requests. The answer is the person's:
/// Pirx neither solves such a test nor ticks "I am not a robot".
public enum PageChallenge: Equatable, Sendable {
    case personTest, tooMany

    /// By what the window shows. `text` is a whole listing, so only words that such pages use, and nothing an article about them would.
    public static func found(in text: String) -> PageChallenge? {
        if text.range(of: test, options: [.regularExpression, .caseInsensitive]) != nil { return .personTest }
        // A page that turns one away says little else.
        if text.count < 2500, text.contains("Window: ") || !text.contains("Done"), text.range(of: limit, options: [.regularExpression, .caseInsensitive]) != nil { return .tooMany }
        return nil
    }

    /// The box itself: "I'm not a robot", "Verify you are human".
    public static func isTest(_ label: String) -> Bool {
        label.count < 120 && label.range(of: box, options: [.regularExpression, .caseInsensitive]) != nil
    }

    public var words: String {
        switch self {
        case .personTest:
            "[The site asks whether a person is here. That is for the person: do not try to answer it, and do not reload. If the page works without it, go on. "
                + "Otherwise call `hand_over` with the browser, tell them in one sentence what to answer, and go on when they say it is done.]"
        case .tooMany:
            "[The site says there were too many requests. Do not open it again now: tell the person, and go on later or more slowly.]"
        }
    }

    private static let box = [
        #"\bI['’]?\s?a?m (not a robot|human)\b"#, #"\bjestem człowiekiem\b"#, #"\bnie jestem robotem\b"#, #"\bverify (that )?you('re| are) (a )?human\b"#,
        #"\b(potwierdź|zweryfikuj),? że jesteś człowiekiem\b"#, #"\bconfirm (that )?you('re| are) (a )?human\b"#, #"\bpress (&|and) hold\b"#, #"\bnaciśnij i przytrzymaj\b"#,
    ].joined(separator: "|")

    /// A control or a frame of the test: the listing puts names in “ ”.
    private static let test = [
        #"(check box|button|frame|group|heading|^#+) ?[^\n]{0,40}("# + box + ")",
        #"(?m)^\W{0,6}("# + box + #")\W{0,40}$"#,
        #"“[^”\n]{0,40}((re|h)CAPTCHA (challenge|checkbox)|(checkbox|challenge) for hCaptcha|Cloudflare security challenge)[^”\n]{0,80}”"#,
        #"\bchecking (if the site connection is secure|your browser before accessing)\b"#,
        #"\bneeds to review the security of your connection\b"#,
        #"\bour systems have detected unusual traffic\b"#, #"\bnietypowy ruch pochodzący z twojej sieci\b"#,
    ].joined(separator: "|")

    private static let limit = [#"\b429\b[^\n]{0,30}too many requests"#, #"\btoo many requests\b"#, #"\bzbyt wiele (żądań|zapytań)\b"#, #"\bzbyt dużo (żądań|zapytań)\b"#].joined(separator: "|")
}
