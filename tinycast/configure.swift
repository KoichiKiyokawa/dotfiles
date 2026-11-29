import AppKit
import Darwin
import Foundation

struct ConfigurationError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

struct CommandSettings: Decodable {
    struct Argument: Decodable {
        let name: String
        let isOptional: Bool
    }

    let id: UUID
    let name: String
    let command: String
    let arguments: [Argument]
    let showsOutput: Bool
}

func preferenceChanges(_ defaults: UserDefaults, command: [String: Any], legacyCommand: String) throws
    -> (commands: Data?, enableSync: Bool)
{
    guard let name = command["name"] as? String, let shell = command["command"] as? String,
        let commandID = (command["id"] as? String).flatMap(UUID.init(uuidString:))
    else { throw ConfigurationError(message: "Invalid custom-commands.json") }

    var current: [[String: Any]] = []
    if let stored = defaults.object(forKey: "customCommands") {
        guard let data = stored as? Data,
            let records = try JSONSerialization.jsonObject(with: data) as? [[String: Any]],
            records.allSatisfy({ record in
                (record["id"] as? String).flatMap(UUID.init(uuidString:)) != nil
                    && record["name"] is String && record["command"] is String
            })
        else { throw ConfigurationError(message: "Unrecognized Tinycast custom command storage") }
        current = records
    }
    let matches = current.indices.filter { index in
        let id = (current[index]["id"] as? String).flatMap(UUID.init(uuidString:))
        let existingShell = current[index]["command"] as? String
        return id == commandID || existingShell == shell || existingShell == legacyCommand
    }
    guard matches.count <= 1, !current.indices.contains(where: { index in
        !matches.contains(index) && (current[index]["name"] as? String)?.caseInsensitiveCompare(name) == .orderedSame
    }) else { throw ConfigurationError(message: "Another Tinycast custom command already uses \(name)") }

    var desired = current
    if let index = matches.first {
        // Keep the UUID that existing shortcuts and favorites refer to.
        desired[index].merge(command.filter { $0.key != "id" }) { _, new in new }
    } else {
        desired.append(command)
    }
    let sync = defaults.object(forKey: "settingsFileEnabled")
    if let sync, CFGetTypeID(sync as CFTypeRef) != CFBooleanGetTypeID() {
        throw ConfigurationError(message: "Unrecognized Tinycast settings sync preference")
    }
    let data = try NSArray(array: current).isEqual(to: desired)
        ? nil : JSONSerialization.data(withJSONObject: desired)
    return (data, sync as? Bool != true)
}

func configure(directory: URL) throws {
    let home = FileManager.default.homeDirectoryForCurrentUser
    let settings = home.appendingPathComponent(".config/tinycast/settings.json")
    guard settings.resolvingSymlinksInPath() == directory.appendingPathComponent("settings.json").resolvingSymlinksInPath(),
        try JSONSerialization.jsonObject(with: Data(contentsOf: settings)) is [String: Any]
    else { throw ConfigurationError(message: "Link tinycast/settings.json with mise bootstrap first") }
    let source = try Data(contentsOf: directory.appendingPathComponent("custom-commands.json"))
    _ = try JSONDecoder().decode(CommandSettings.self, from: source)
    guard let command = try JSONSerialization.jsonObject(with: source) as? [String: Any] else {
        throw ConfigurationError(message: "Invalid custom-commands.json")
    }
    let legacyPath = directory.appendingPathComponent("commands/keep-awake.zsh").path
        .replacingOccurrences(of: "'", with: "'\\''")
    let legacyCommand = "/bin/zsh -f '\(legacyPath)' \"$@\""

    let lock = FileManager.default.temporaryDirectory.appendingPathComponent("dotfiles-tinycast-configure.lock")
    let descriptor = Darwin.open(lock.path, O_CREAT | O_WRONLY, 0o600)
    guard descriptor >= 0 else { throw ConfigurationError(message: "Could not open Tinycast configuration lock") }
    defer { close(descriptor) }
    guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
        throw ConfigurationError(message: "Another process is configuring Tinycast")
    }

    let bundleID = "com.abueammar.tinycast"
    guard let defaults = UserDefaults(suiteName: bundleID) else {
        throw ConfigurationError(message: "Could not read Tinycast preferences")
    }
    var changes = try preferenceChanges(defaults, command: command, legacyCommand: legacyCommand)
    guard changes.commands != nil || changes.enableSync else { return }

    let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
    defer {
        if running.contains(where: \.isTerminated) {
            _ = try? Process.run(URL(fileURLWithPath: "/usr/bin/open"), arguments: ["-g", "-b", bundleID])
        }
    }
    running.forEach { _ = $0.terminate() }
    let deadline = Date().addingTimeInterval(10)
    while running.contains(where: { !$0.isTerminated }) {
        guard Date() < deadline else { throw ConfigurationError(message: "Tinycast did not quit; try again after quitting it") }
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))
    }
    changes = try preferenceChanges(defaults, command: command, legacyCommand: legacyCommand)
    if let commands = changes.commands { defaults.set(commands, forKey: "customCommands") }
    if changes.enableSync { defaults.set(true, forKey: "settingsFileEnabled") }
    guard defaults.synchronize() else { throw ConfigurationError(message: "Could not save Tinycast preferences") }
}

do {
    guard CommandLine.arguments.count == 2 else {
        throw ConfigurationError(message: "Usage: swift configure.swift <tinycast-directory>")
    }
    try configure(directory: URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true).standardizedFileURL)
} catch {
    fputs("Tinycast: \(error.localizedDescription)\n", stderr)
    exit(1)
}
