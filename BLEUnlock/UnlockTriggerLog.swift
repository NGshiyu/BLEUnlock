import Foundation

enum UnlockLogRetention: Int, CaseIterable {
    case hours6 = 21600
    case hours12 = 43200
    case day1 = 86400
    case days7 = 604800
    case days15 = 1296000

    static let `default` = UnlockLogRetention.day1
    static let defaultsKey = "unlockLogRetention"

    static func resolved(_ rawValue: Int) -> UnlockLogRetention {
        UnlockLogRetention(rawValue: rawValue) ?? .default
    }

    var duration: TimeInterval {
        TimeInterval(rawValue)
    }
}

enum UnlockTriggerAction: String, Codable {
    case password
    case watch
}

enum UnlockTriggerReason: String, Codable {
    case close
    case logic
    case wake
    case screensaver
}

struct UnlockTriggerLogEntry: Codable, Equatable {
    var timestamp: TimeInterval
    var action: UnlockTriggerAction
    var reason: UnlockTriggerReason
    var unlockLogic: Int
    var deviceName: String
    var deviceIdentifier: String
}

final class UnlockTriggerLogStore {
    private(set) var entries: [UnlockTriggerLogEntry] = []
    private(set) var retention: UnlockLogRetention
    private let fileURL: URL
    private let defaults: UserDefaults
    private let fileManager: FileManager

    init(fileURL: URL = UnlockTriggerLogStore.defaultFileURL(),
         defaults: UserDefaults = .standard,
         fileManager: FileManager = .default) {
        self.fileURL = fileURL
        self.defaults = defaults
        self.fileManager = fileManager
        if defaults.object(forKey: UnlockLogRetention.defaultsKey) != nil {
            retention = UnlockLogRetention.resolved(defaults.integer(forKey: UnlockLogRetention.defaultsKey))
        } else {
            retention = .default
        }
        load()
    }

    static func defaultFileURL(fileManager: FileManager = .default) -> URL {
        let base = (try? fileManager.url(for: .applicationSupportDirectory,
                                         in: .userDomainMask,
                                         appropriateFor: nil,
                                         create: true))
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        let directory = base.appendingPathComponent("BLEUnlock", isDirectory: true)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("unlock-trigger-log.json")
    }

    func load(now: TimeInterval = Date().timeIntervalSince1970) {
        guard fileManager.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([UnlockTriggerLogEntry].self, from: data) else {
            entries = []
            return
        }
        entries = decoded
        prune(now: now)
    }

    func append(_ entry: UnlockTriggerLogEntry, now: TimeInterval = Date().timeIntervalSince1970) {
        entries.append(entry)
        prune(now: now)
    }

    func setRetention(_ retention: UnlockLogRetention, now: TimeInterval = Date().timeIntervalSince1970) {
        self.retention = retention
        defaults.set(retention.rawValue, forKey: UnlockLogRetention.defaultsKey)
        prune(now: now)
    }

    @discardableResult
    func prune(now: TimeInterval = Date().timeIntervalSince1970) -> Bool {
        let cutoff = now - retention.duration
        let kept = entries.filter { $0.timestamp >= cutoff }
        let changed = kept.count != entries.count
        entries = kept
        if changed || !fileManager.fileExists(atPath: fileURL.path) {
            save()
        }
        return changed
    }

    private func save() {
        let directory = fileURL.deletingLastPathComponent()
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
