import AppKit
import Foundation
import UniformTypeIdentifiers

struct AppErrorState: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

struct IdentifiedUUID: Identifiable {
    let id: UUID
}

@MainActor
enum SavePanelWriter {
    static func writeData(_ data: Data, suggestedName: String, contentType: UTType) throws {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [contentType]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = suggestedName

        guard panel.runModal() == .OK, let url = panel.url else {
            return
        }

        try data.write(to: url, options: .atomic)
    }

    static func writeString(_ string: String, suggestedName: String, contentType: UTType) throws {
        guard let data = string.data(using: .utf8) else {
            return
        }

        try writeData(data, suggestedName: suggestedName, contentType: contentType)
    }
}

extension String {
    func trimmed() -> String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func ifEmpty(_ fallback: String) -> String {
        trimmed().isEmpty ? fallback : self
    }

    var hasBulletPrefix: Bool {
        hasPrefix("- ") || hasPrefix("* ") || hasPrefix("• ")
    }

    func removingBulletPrefix() -> String {
        let bulletPrefixes = ["- ", "* ", "• "]
        for prefix in bulletPrefixes where hasPrefix(prefix) {
            return String(dropFirst(prefix.count))
        }

        return self
    }

    func contains(anyOf needles: [String]) -> Bool {
        needles.contains { contains($0) }
    }

    func titleCandidate(fallbackIndex: Int) -> String {
        let candidate = trimmed()
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "  ", with: " ")
            .trimmed()

        if candidate.isEmpty {
            return "Draft Ticket \(fallbackIndex)"
        }

        let words = candidate.split(separator: " ")
        if words.count <= 8 {
            return candidate.prefix(70).description
        }

        return words.prefix(8).joined(separator: " ").prefix(70).description
    }

    func slugified() -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-"))
        let cleaned = lowercased()
            .replacingOccurrences(of: " ", with: "-")
            .unicodeScalars
            .filter { allowed.contains($0) || $0 == "-" }

        let result = String(String.UnicodeScalarView(cleaned))
            .replacingOccurrences(of: "--", with: "-")
            .trimmedCharacters(in: CharacterSet(charactersIn: "-"))

        return result.isEmpty ? "export" : result
    }

    func trimmedCharacters(in set: CharacterSet) -> String {
        trimmingCharacters(in: set)
    }
}

extension Array where Element == String {
    func joinedList(defaultText: String = "None") -> String {
        isEmpty ? defaultText : joined(separator: ", ")
    }

    func bulletedList(defaultText: String = "None") -> String {
        isEmpty ? defaultText : map { "- \($0)" }.joined(separator: "\n")
    }

    static func fromCommaSeparated(_ value: String) -> [String] {
        value
            .split(separator: ",")
            .map { String($0).trimmed() }
            .filter { $0.isEmpty == false }
    }

    static func fromLineSeparated(_ value: String) -> [String] {
        value
            .split(whereSeparator: \.isNewline)
            .map { String($0).trimmed() }
            .filter { $0.isEmpty == false }
    }
}

extension Array {
    func chunked(into size: Int) -> [[Element]] {
        guard size > 0 else { return [self] }

        return stride(from: 0, to: count, by: size).map { index in
            Array(self[index ..< Swift.min(index + size, count)])
        }
    }
}

extension Encodable {
    func encodedJSONString() -> String? {
        guard let data = try? JSONEncoder.workspace.encode(self) else {
            return nil
        }

        return String(data: data, encoding: .utf8)
    }
}
