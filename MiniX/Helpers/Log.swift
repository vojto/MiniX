import Foundation
import os

/*
 * Writes what the app does to a daily log file, so we can see how it really behaves.
 * A daily routine reads these files to look for bugs (see docs/LOGGING.md).
 *
 * One line per event: "2026-12-11 09:41:02.123 INFO [sync] message". Files are
 * Library/Logs/MiniX/minix-YYYY-MM-DD.log inside the app's sandbox container, kept 14 days.
 * Lines also go to the system log (Console.app, subsystem "MiniX").
 * Never log tokens or post text: IDs, counts, handles, timings and errors only.
 */

nonisolated enum Log {
    static let directory = URL.libraryDirectory.appending(path: "Logs/MiniX", directoryHint: .isDirectory)
    private static let keepDays = 14
    private static let queue = DispatchQueue(label: "MiniX.log")
    private static let systemLog = Logger(subsystem: "MiniX", category: "app")

    static func info(_ area: String, _ message: String) {
        write("INFO", area, message)
    }

    static func error(_ area: String, _ message: String) {
        write("ERROR", area, message)
    }

    /// Call once at launch: deletes log files older than 14 days and logs the app version.
    static func start() {
        queue.async { deleteOldFiles() }
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        Log.info("app", "Started MiniX \(version) (\(build)) on macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
    }

    private static func write(_ level: String, _ area: String, _ message: String) {
        let now = Date.now
        systemLog.log("\(level, privacy: .public) [\(area, privacy: .public)] \(message, privacy: .public)")
        queue.async {
            let line = "\(timestamp(now)) \(level) [\(area)] \(message)\n"
            append(line, to: directory.appending(path: "minix-\(day(now)).log"))
        }
    }

    private static func append(_ line: String, to file: URL) {
        let data = Data(line.utf8)
        if let handle = try? FileHandle(forWritingTo: file) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try? data.write(to: file)
        }
    }

    private static func deleteOldFiles() {
        let cutoff = Date.now.addingTimeInterval(-Double(keepDays) * 86400)
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        for file in files where file.pathExtension == "log" {
            let modified = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .now
            if modified < cutoff { try? FileManager.default.removeItem(at: file) }
        }
    }

    private static func timestamp(_ date: Date) -> String {
        date.formatted(.verbatim(
            "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits):\(second: .twoDigits).\(secondFraction: .fractional(3))",
            timeZone: .current, calendar: .current
        ))
    }

    private static func day(_ date: Date) -> String {
        date.formatted(.verbatim("\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits)", timeZone: .current, calendar: .current))
    }
}
