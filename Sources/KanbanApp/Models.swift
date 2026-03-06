import Foundation

enum BoardStatus: String, Codable, CaseIterable, Identifiable {
    case backlog
    case doing
    case blocked
    case done

    var id: String { rawValue }

    var title: String {
        switch self {
        case .backlog: "Backlog"
        case .doing: "Doing"
        case .blocked: "Blocked"
        case .done: "Done"
        }
    }
}

enum TicketPriority: String, Codable, CaseIterable, Identifiable {
    case p0 = "P0"
    case p1 = "P1"
    case p2 = "P2"
    case p3 = "P3"

    var id: String { rawValue }
}

enum PromptTemplateKind: String, Codable, CaseIterable, Identifiable {
    case implementation
    case clarifyingQuestions

    var id: String { rawValue }

    var title: String {
        switch self {
        case .implementation: "Implementation Prompt"
        case .clarifyingQuestions: "Clarifying Questions Prompt"
        }
    }
}

enum LLMJobType: String, Codable {
    case extractTickets
}

enum LLMJobStatus: String, Codable {
    case queued
    case running
    case succeeded
    case failed
    case canceled
}

enum DraftReviewStatus: String, Codable, CaseIterable, Identifiable {
    case unreviewed
    case accepted
    case rejected

    var id: String { rawValue }

    var title: String {
        switch self {
        case .unreviewed: "Unreviewed"
        case .accepted: "Accepted"
        case .rejected: "Rejected"
        }
    }
}

enum Granularity: String, Codable, CaseIterable, Identifiable {
    case coarse
    case medium
    case fine

    var id: String { rawValue }

    var title: String {
        rawValue.capitalized
    }

    var defaultMaxTickets: Int {
        switch self {
        case .coarse: 4
        case .medium: 8
        case .fine: 12
        }
    }
}

enum ProjectSection: String, CaseIterable, Identifiable {
    case board
    case notes

    var id: String { rawValue }
}

struct Project: Codable, Identifiable, Hashable {
    let id: UUID
    var name: String
    var rootPathBookmark: Data?
    var rootPathDisplay: String
    var archivedAt: Date?
    let createdAt: Date
    var updatedAt: Date
    var defaultContextPath: String?
    var color: String?

    var isArchived: Bool {
        archivedAt != nil
    }

    var contextFileURL: URL? {
        guard let defaultContextPath else {
            return nil
        }

        return URL(fileURLWithPath: rootPathDisplay).appending(path: defaultContextPath)
    }
}

struct Note: Codable, Identifiable, Hashable {
    let id: UUID
    let projectId: UUID
    var title: String
    var body: String
    var meetingAt: Date
    var attendees: String
    var tags: [String]
    let createdAt: Date
    var updatedAt: Date
    var finalizedAt: Date?

    var displayTitle: String {
        let trimmedTitle = title.trimmed()
        if trimmedTitle.isEmpty {
            return "Meeting — \(meetingAt.formatted(date: .abbreviated, time: .shortened))"
        } else {
            return trimmedTitle
        }
    }

    var excerpt: String {
        body
            .replacingOccurrences(of: "\n", with: " ")
            .trimmed()
            .prefix(120)
            .description
    }
}

struct Ticket: Codable, Identifiable, Hashable {
    let id: UUID
    let projectId: UUID
    var status: BoardStatus
    var title: String
    var problem: String
    var proposal: String
    var acceptanceCriteria: [String]
    var priority: TicketPriority
    var effort: String?
    var tags: [String]
    let createdAt: Date
    var updatedAt: Date
    var questions: [String]
    var assumptions: [String]
    var sortOrder: Int
}

struct TicketSource: Codable, Identifiable, Hashable {
    let id: UUID
    let ticketId: UUID
    let noteId: UUID
    var excerpt: String
    let createdAt: Date
}

struct PromptTemplate: Codable, Identifiable, Hashable {
    let id: UUID
    let kind: PromptTemplateKind
    var name: String
    var template: String
    let createdAt: Date
    var updatedAt: Date
}

struct LLMJob: Codable, Identifiable, Hashable {
    let id: UUID
    let type: LLMJobType
    let projectId: UUID
    let noteId: UUID
    var status: LLMJobStatus
    var requestSummary: String
    var errorMessage: String?
    let createdAt: Date
    var updatedAt: Date
}

struct DraftTicket: Codable, Identifiable, Hashable {
    let id: UUID
    var reviewStatus: DraftReviewStatus
    var title: String
    var problem: String
    var proposal: String
    var acceptanceCriteria: [String]
    var priority: TicketPriority
    var effort: String?
    var tags: [String]
    var questions: [String]
    var assumptions: [String]
    var sourceExcerpts: [String]
}

struct ExtractionDraft: Codable, Identifiable, Hashable {
    let id: UUID
    let projectId: UUID
    let noteId: UUID
    let includeContext: Bool
    let granularity: Granularity
    var drafts: [DraftTicket]
    let rawResponse: String?
    let createdAt: Date
}

struct WorkspaceSnapshot: Codable, Hashable {
    var projects: [Project]
    var notes: [Note]
    var tickets: [Ticket]
    var ticketSources: [TicketSource]
    var promptTemplates: [PromptTemplate]
    var jobs: [LLMJob]

    static func empty() -> WorkspaceSnapshot {
        WorkspaceSnapshot(
            projects: [],
            notes: [],
            tickets: [],
            ticketSources: [],
            promptTemplates: PromptTemplate.defaults,
            jobs: []
        )
    }
}

struct ProjectExportBundle: Codable {
    let version: Int
    let exportedAt: Date
    let project: Project
    let notes: [Note]
    let tickets: [Ticket]
    let ticketSources: [TicketSource]
    let jobs: [LLMJob]
}
