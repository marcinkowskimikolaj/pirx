import Foundation

// ---------------------------------------------------------------------------
// Konfiguracja › Dodatki › Inni agenci: adds Pirx to Claude Code and Codex.
// Both have a command for it, so their files are only read here.
// ---------------------------------------------------------------------------

enum AgentClient: String, CaseIterable, Identifiable, Sendable {
    case claudeCode, codex
    var id: Self { self }
    var name: String { self == .claudeCode ? "Claude Code" : "Codex" }
}

enum AgentConnection: Equatable, Sendable {
    /// Not on this Mac, or somewhere Pirx does not look.
    case missing
    /// Without Pirx, or with a path where Pirx no longer is.
    case found
    case added
}

struct AgentConnectError: Error {}

/// Finds the agents, and adds Pirx to one or takes it out. Reads files and
/// waits for commands, so it runs off the main thread.
struct AgentInstaller: Sendable {
    var home = FileManager.default.homeDirectoryForCurrentUser
    var environment = ProcessInfo.processInfo.environment
    /// Folders with commands; an app does not get the PATH of the Terminal.
    var folders: [URL]?
    var timeout: TimeInterval = 30

    func state(of client: AgentClient, executable: String) -> AgentConnection {
        guard tool(client) != nil else { return .missing }
        return entry(of: client) == Entry(command: executable, servesAgents: true) ? .added : .found
    }

    /// Adds Pirx, in place of an old entry.
    func connect(_ client: AgentClient, executable: String) throws {
        if entry(of: client) != nil { try run(client, removal(client)) }
        try run(client, addition(client, executable: executable))
        // The settings count, not what the command says.
        guard state(of: client, executable: executable) == .added else { throw AgentConnectError() }
    }

    func remove(_ client: AgentClient) throws {
        try run(client, removal(client))
        guard entry(of: client) == nil else { throw AgentConnectError() }
    }

    private func addition(_ client: AgentClient, executable: String) -> [String] {
        ["mcp", "add"] + (client == .claudeCode ? ["--scope", "user"] : []) + ["pirx", "--", executable, "--mcp"]
    }

    private func removal(_ client: AgentClient) -> [String] {
        ["mcp", "remove"] + (client == .claudeCode ? ["--scope", "user"] : []) + ["pirx"]
    }

    // MARK: Commands

    private func tool(_ client: AgentClient) -> URL? {
        let name = client == .codex ? "codex" : "claude"
        return (folders ?? usualFolders).lazy.map { $0.appending(path: name) }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    private var usualFolders: [URL] {
        let inHome = [
            ".local/bin", ".claude/local", ".bun/bin", ".volta/bin", ".npm-global/bin", "Library/pnpm",
            ".local/share/mise/shims", ".asdf/shims",
        ].map { home.appending(path: $0) }
        let shared = [
            "/opt/homebrew/bin", "/usr/local/bin", "/Applications/Codex.app/Contents/Resources",
        ].map { URL(filePath: $0) }
        let path = (environment["PATH"] ?? "").split(separator: ":").map { URL(filePath: String($0)) }
        return path + inHome + shared + nodeFolders(".nvm/versions/node", "bin")
            + nodeFolders(".local/share/fnm/node-versions", "installation/bin")
    }

    /// The commands of each version of Node, the newest first.
    private func nodeFolders(_ versions: String, _ commands: String) -> [URL] {
        let root = home.appending(path: versions)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? []
        return names.sorted { $0.compare($1, options: .numeric) == .orderedDescending }
            .map { root.appending(path: $0).appending(path: commands) }
    }

    private func run(_ client: AgentClient, _ arguments: [String]) throws {
        guard let tool = tool(client) else { throw AgentConnectError() }
        let process = Process()
        process.executableURL = tool
        process.arguments = arguments
        process.currentDirectoryURL = home
        var environment = environment
        // A command installed with npm starts the `node` next to it.
        environment["PATH"] = [tool.deletingLastPathComponent().path, environment["PATH"] ?? "/usr/bin:/bin"]
            .joined(separator: ":")
        process.environment = environment
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let ended = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in ended.signal() }
        try process.run()
        guard ended.wait(timeout: .now() + timeout) == .success else {
            process.terminate()
            throw AgentConnectError()
        }
        guard process.terminationStatus == 0 else { throw AgentConnectError() }
    }

    // MARK: Settings files

    struct Entry: Equatable {
        var command: String
        var servesAgents: Bool
    }

    private func entry(of client: AgentClient) -> Entry? {
        guard let data = try? Data(contentsOf: file(of: client)) else { return nil }
        return client == .codex ? Self.codexEntry(String(decoding: data, as: UTF8.self)) : Self.claudeEntry(data)
    }

    private func file(of client: AgentClient) -> URL {
        func folder(_ variable: String) -> URL? {
            environment[variable].flatMap { $0.isEmpty ? nil : URL(filePath: $0) }
        }
        return switch client {
        case .claudeCode: (folder("CLAUDE_CONFIG_DIR") ?? home).appending(path: ".claude.json")
        case .codex: (folder("CODEX_HOME") ?? home.appending(path: ".codex")).appending(path: "config.toml")
        }
    }

    static func claudeEntry(_ data: Data) -> Entry? {
        let settings = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let entry = (settings?["mcpServers"] as? [String: Any])?["pirx"] as? [String: Any] else { return nil }
        return Entry(command: entry["command"] as? String ?? "", servesAgents: (entry["args"] as? [Any])?.contains { $0 as? String == "--mcp" } == true)
    }

    /// The table Codex writes for a server; enough of TOML to read that one.
    static func codexEntry(_ toml: String) -> Entry? {
        var inside = false
        var command: String?
        var servesAgents = false
        for line in toml.split(whereSeparator: \.isNewline).map({ $0.trimmingCharacters(in: .whitespaces) }) {
            if line.hasPrefix("[") {
                if inside { break }
                inside = line.hasPrefix("[mcp_servers.pirx]") || line.hasPrefix("[mcp_servers.\"pirx\"]")
            } else if inside {
                if line.contains("\"--mcp\"") || line.contains("'--mcp'") { servesAgents = true }
                let parts = line.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                guard parts.count == 2, parts[0] == "command" else { continue }
                command = parts[1].hasPrefix("'")
                    ? String(parts[1].dropFirst().prefix { $0 != "'" })
                    : (try? JSONDecoder().decode(String.self, from: Data(parts[1].utf8))) ?? parts[1]
            }
        }
        return inside ? Entry(command: command ?? "", servesAgents: servesAgents) : nil
    }
}
