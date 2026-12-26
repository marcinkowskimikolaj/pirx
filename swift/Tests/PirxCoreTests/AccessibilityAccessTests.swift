import Testing
@testable import PirxCore

@Suite struct AccessibilityAccessTests {
    @Test func findsTheAllAppsConstantsWhereMacOSHasThem() {
        for name in ["kAXTrustedCheckOptionTargetBundleIdentifier", "kAXTrustedCheckTargetAllApplications"] {
            #expect((AccessibilityAccess.systemConstant(name) != nil) == AccessibilityAccess.isSplit)
        }
        #expect(AccessibilityAccess.systemConstant("kAXNoSuchConstant") == nil)
    }
}
