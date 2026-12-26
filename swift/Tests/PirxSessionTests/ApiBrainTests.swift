import Foundation
import Testing
@testable import PirxSession

@Suite struct ApiBrainTests {
    @Test("A model is asked only over an encrypted connection or on this Mac", arguments: [
        ("http://localhost:11434/v1", "http://localhost:11434/v1/chat/completions"), ("https://openrouter.ai/api/v1/", "https://openrouter.ai/api/v1/chat/completions"),
        ("https://a.example/v1/chat/completions", "https://a.example/v1/chat/completions"), ("http://a.example/v1", nil), ("http://localhost.evil.example/v1", nil),
        ("https://klucz@a.example/v1", nil), ("file:///etc/passwd", nil), ("", nil), ("ollama", nil),
    ])
    func addresses(address: String, url: String?) { #expect(ApiBrain.Place(address: address).url?.absoluteString == url) }

    @Test("Calls are put together from their pieces, with and without an index")
    func pieces() {
        func call(_ index: Int?, _ id: String?, _ name: String?, _ arguments: String) -> [String: Any] {
            var part: [String: Any] = ["function": ["name": name as Any?, "arguments": arguments].compactMapValues { $0 }]
            part["index"] = index
            part["id"] = id
            return ["choices": [["delta": ["tool_calls": [part]]]]]
        }
        var streamed = ApiBrain.Answer()
        [call(0, "a", "look", ""), call(0, nil, nil, "{\"app\":"), call(1, "b", "press", "{}"), call(0, nil, nil, "\"Notes\"}")].forEach { streamed.add($0) }
        #expect(streamed.calls == [.init(id: "a", name: "look", arguments: "{\"app\":\"Notes\"}"), .init(id: "b", name: "press", arguments: "{}")])
        // Ollama: whole calls, all with the index 0.
        var whole = ApiBrain.Answer()
        [call(0, "a", "look", "{}"), call(0, "b", "press", "{\"keys\":\"tab\"}")].forEach { whole.add($0) }
        #expect(whole.calls.map(\.name) == ["look", "press"])
    }

    @Test("The model gets every tool but the consent, and nothing that JSON cannot carry")
    func tools() throws {
        let names = ApiBrain.tools.compactMap { ($0["function"] as? [String: Any])?["name"] as? String }
        #expect(names.contains("steps") && names.contains("look") && !names.contains("consent"))
        #expect(JSONSerialization.isValidJSONObject(ApiBrain.tools))
    }

    @Test("What went wrong is said in Polish, with what to do")
    func problems() {
        #expect(ApiBrain.words(status: 401, body: "").contains("Klucz"))
        #expect(ApiBrain.words(status: 400, body: #"{"error":{"message":"model does not support tools"}}"#).hasSuffix("model does not support tools"))
        #expect(ApiBrain.words(for: URLError(.cannotConnectToHost), isLocal: true).contains("Ollam"))
    }
}
