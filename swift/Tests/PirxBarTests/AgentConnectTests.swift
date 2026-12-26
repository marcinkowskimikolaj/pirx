import Foundation
import Testing
@testable import PirxBar

@Suite struct AgentConnectTests {
    private let app = "/Applications/Pirx.app/Contents/MacOS/Pirx"

    @Test("Codex's own table is read")
    func codex() {
        let toml = """
            [mcp_servers.other]
            command = "x"

            [mcp_servers.pirx]
            command = "/A \\"b\\"/Pirx"
            args = ["--mcp"]

            [mcp_servers.pirx.env]
            command = "no"
            """
        #expect(AgentInstaller.codexEntry(toml) == .init(command: "/A \"b\"/Pirx", servesAgents: true))
        #expect(AgentInstaller.codexEntry("[mcp_servers.pirx2]\ncommand = \"x\"") == nil)
    }

    @Test("Claude Code is changed with its own command, and an old entry goes first")
    func command() throws {
        let home = FileManager.default.temporaryDirectory.appending(path: "pirx-connect-\(UUID().uuidString)"), bin = home.appending(path: "bin")
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: home) }
        // Stands in for `claude`: notes its arguments and writes the entry.
        let tool = bin.appending(path: "claude")
        try Data("""
            #!/bin/sh
            echo "$@" >> log
            if [ "$2" = remove ]; then echo '{}' > .claude.json
            else echo "{\\"mcpServers\\":{\\"pirx\\":{\\"command\\":\\"$7\\",\\"args\\":[\\"$8\\"]}}}" > .claude.json; fi

            """.utf8).write(to: tool)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tool.path)
        let installer = AgentInstaller(home: home, environment: [:], folders: [bin], timeout: 5)
        #expect(installer.state(of: .codex, executable: app) == .missing && installer.state(of: .claudeCode, executable: app) == .found)
        try installer.connect(.claudeCode, executable: "/old")
        #expect(installer.state(of: .claudeCode, executable: app) == .found)
        try installer.connect(.claudeCode, executable: app)
        #expect(installer.state(of: .claudeCode, executable: app) == .added)
        try installer.remove(.claudeCode)
        #expect(try String(contentsOf: home.appending(path: "log"), encoding: .utf8).split(separator: "\n") == [
            "mcp add --scope user pirx -- /old --mcp", "mcp remove --scope user pirx", "mcp add --scope user pirx -- \(app) --mcp", "mcp remove --scope user pirx",
        ])
    }
}
