import Foundation

/// Which requests may mean the control under the mouse.
public struct PointingSettings: Equatable, Sendable {
    /// "Click this" clicks what is under the mouse.
    public var clicks = true
    /// "What does this do?" is about what is under the mouse.
    public var answers = true

    private static let clicksKey = "pirx.pointerClicks"
    private static let answersKey = "pirx.pointerAnswers"

    public init(clicks: Bool = true, answers: Bool = true) {
        self.clicks = clicks
        self.answers = answers
    }

    public static func load(from defaults: UserDefaults = .standard) -> PointingSettings {
        PointingSettings(
            clicks: defaults.object(forKey: clicksKey) as? Bool ?? true,
            answers: defaults.object(forKey: answersKey) as? Bool ?? true
        )
    }

    public func save(to defaults: UserDefaults = .standard) {
        defaults.set(clicks, forKey: Self.clicksKey)
        defaults.set(answers, forKey: Self.answersKey)
    }
}
