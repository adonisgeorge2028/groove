import Foundation

/// Listening diary: one CSV line per song, kept on your Mac only.
enum Diary {
    static var url: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Groove", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("diary.csv")
    }

    static func log(_ t: Track) {
        func q(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
        let line = "\(ISO8601DateFormatter().string(from: Date())),\(q(t.title)),\(q(t.artist)),\(q(t.album)),\(t.source)\n"
        if !FileManager.default.fileExists(atPath: url.path) {
            try? "time,title,artist,album,source\n".write(to: url, atomically: true, encoding: .utf8)
        }
        if let h = try? FileHandle(forWritingTo: url), let d = line.data(using: .utf8) {
            h.seekToEndOfFile(); h.write(d); try? h.close()
        }
    }
}
