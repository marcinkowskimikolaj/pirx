import Foundation
import PirxCore
import Testing

@testable import PirxSession

@Suite struct AddOnTests {
    @Test("Only tools that plainly read can be allowed for good", arguments: [
        ("mcp__claude_ai_Gmail__search_threads", true), ("mcp__claude_ai_Gmail__get_message", true), ("mcp__valora__get_assets", true),
        ("mcp__x__list-events", true), ("mcp__claude_ai_Gmail__send_message", false), ("mcp__claude_ai_Gmail__trash_thread", false),
        ("mcp__x__get_and_delete", false), ("mcp__x__przelew", false), ("mcp__sql__query", false), ("mcp__x__find_and_replace", false), ("mcp__x__list_unsubscribe", false), ("mcp__x__download", false), ("mcp__x__search_and_reply", false),
        ("mcp__valora__preview_plan", true), ("mcp__valora__realize_plan", false),
    ])
    func reading(name: String, reads: Bool) {
        let tool = ToolUse(name: name, input: "{}")
        #expect(tool.onlyReads == reads)
        let allowed = AllowedTools(defaults: UserDefaults(suiteName: NSTemporaryDirectory() + UUID().uuidString)!)
        allowed.allow(tool)
        #expect(allowed.names.isEmpty != reads)
    }

    @Test func names() {
        let tool = ToolUse(name: "mcp__claude_ai_Google_Calendar__list_events", input: "")
        #expect(tool.addOn == "Google Calendar" && tool.action == "list events")
    }

    @Test("Connectors that are not chosen are refused by name")
    func refusing() {
        func answer(_ servers: [(String, String)]) -> [String: Any] {
            ["type": "control_response", "response": ["subtype": "success", "response": ["mcpServers": servers.map { ["name": $0.0, "status": $0.1] }]]]
        }
        let news = AddOns.connectors(in: answer([
            ("claude.ai Gmail", "connected"), ("claude.ai ElevenLabs (2)", "connected"), ("claude.ai Notion", "needs-auth"), ("valora", "connected"),
        ]))
        let known = news?.names ?? []
        #expect(known == ["ElevenLabs (2)", "Gmail"] && news?.isPending == false)
        #expect(AddOns.connectors(in: answer([]))?.isPending == true)
        #expect(AddOns.connectors(in: ["type": "system"]) == nil)
        #expect(AddOns(known: known, chosen: ["Gmail"]).refused == ["mcp__claude_ai_ElevenLabs_2"])
        #expect(!AddOns(known: known).usesAccount)
    }

    @Test func leftoversGoAndNothingElse() throws {
        let folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("sf-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        for name in ["brain-a.json", "brain-a.txt", "action-log.jsonl", "own.sock", "glos.json"] {
            try Data().write(to: folder.appendingPathComponent(name))
        }
        ClaudeBrain.removeLeftovers(in: folder)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() == ["action-log.jsonl", "glos.json", "own.sock"])
    }

    @Test("An add-on is an address or a command, and never takes our own name")
    func servers() {
        #expect(AddOns.Server(name: "a", target: "https://a.example/mcp").config?["url"] as? String == "https://a.example/mcp")
        #expect(AddOns.Server(name: "a", target: "npx cos").config?["command"] as? String == "/bin/zsh")
        #expect(AddOns.Server(name: "a", target: "http://a.example").config == nil)
        #expect(AddOns.Server(name: "a", target: " ").config == nil)
        let all = AddOns(servers: [.init(name: "mac", target: "npx x"), .init(name: "Mój bank", target: "npx y"), .init(name: "z", target: "npx z", isOn: false)])
        #expect(all.active.map(\.key) == ["M_j_bank"])
    }

    @Test("An outside agent cannot ask for consent, our own Claude can")
    func whoMayAsk() {
        for isOwn in [false, true] {
            nonisolated(unsafe) var said: [[String: Any]] = []
            let relay = AgentRelay(url: URL(fileURLWithPath: "/tmp/sf-none"), isOwn: isOwn) {
                said.append((try? JSONSerialization.jsonObject(with: $0) as? [String: Any]) ?? [:])
            }
            relay.receive(#"{"jsonrpc":"2.0","id":1,"method":"tools/list"}"#)
            let tools = (said.last?["result"] as? [String: Any])?["tools"] as? [[String: Any]] ?? []
            #expect(tools.contains { $0["name"] as? String == "consent" } == isOwn)
            if !isOwn {
                relay.receive(#"{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"consent","arguments":{}}}"#)
                #expect((said.last?["error"] as? [String: Any]) != nil)
            }
        }
    }
}
