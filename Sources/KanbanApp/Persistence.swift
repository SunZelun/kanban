import Foundation

final class WorkspacePersistence {
    let baseDirectory: URL
    private let fileManager: FileManager

    init(baseDirectory: URL? = nil, fileManager: FileManager = .default) {
        self.fileManager = fileManager

        if let baseDirectory {
            self.baseDirectory = baseDirectory
        } else if let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            self.baseDirectory = appSupport.appending(path: "MeetingMemoryKanban")
        } else {
            self.baseDirectory = URL(fileURLWithPath: NSTemporaryDirectory()).appending(path: "MeetingMemoryKanban")
        }
    }

    var snapshotURL: URL {
        baseDirectory.appending(path: "workspace.json")
    }

    func load() -> WorkspaceSnapshot {
        do {
            if fileManager.fileExists(atPath: snapshotURL.path) == false {
                return WorkspaceSnapshot.empty()
            }

            let data = try Data(contentsOf: snapshotURL)
            var snapshot = try JSONDecoder.workspace.decode(WorkspaceSnapshot.self, from: data)

            if snapshot.promptTemplates.isEmpty {
                snapshot.promptTemplates = PromptTemplate.defaults
            }

            return snapshot
        } catch {
            return WorkspaceSnapshot.empty()
        }
    }

    func save(_ snapshot: WorkspaceSnapshot) throws {
        try fileManager.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        let data = try JSONEncoder.workspace.encode(snapshot)
        try data.write(to: snapshotURL, options: .atomic)
    }
}

extension JSONEncoder {
    static var workspace: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

extension JSONDecoder {
    static var workspace: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
