import XCTest
@testable import KanbanApp

final class KanbanAppTests: XCTestCase {
    func testPromptRendererIncludesProjectContextAndSources() {
        let now = Date()
        let project = Project(
            id: UUID(),
            name: "Acme",
            rootPathBookmark: nil,
            rootPathDisplay: "/tmp/acme",
            archivedAt: nil,
            createdAt: now,
            updatedAt: now,
            defaultContextPath: "PROJECT_CONTEXT.md",
            color: nil
        )
        let ticket = Ticket(
            id: UUID(),
            projectId: project.id,
            status: .backlog,
            title: "Ship board filters",
            problem: "Users cannot narrow the board during meetings.",
            proposal: "Add tag and priority filters.",
            acceptanceCriteria: ["Filters update the visible cards.", "Selection persists while the project is open."],
            priority: .p1,
            effort: "M",
            tags: ["frontend", "ux"],
            createdAt: now,
            updatedAt: now,
            questions: ["Should archived tickets be filterable?"],
            assumptions: ["Assumes existing board cards already expose tags."],
            sortOrder: 0
        )
        let template = PromptTemplate.defaults.first(where: { $0.kind == .implementation })!
        let rendered = PromptRenderer.render(
            template: template,
            project: project,
            ticket: ticket,
            sources: [
                TicketSource(
                    id: UUID(),
                    ticketId: ticket.id,
                    noteId: UUID(),
                    excerpt: "Need filters for large project boards.",
                    createdAt: now
                )
            ],
            projectContext: "Frontend is SwiftUI. Backend is Python."
        )

        XCTAssertTrue(rendered.contains("Ship board filters"))
        XCTAssertTrue(rendered.contains("Need filters for large project boards."))
        XCTAssertTrue(rendered.contains("Frontend is SwiftUI. Backend is Python."))
    }

    func testOfflineExtractionProducesTraceableDrafts() async throws {
        let now = Date()
        let project = Project(
            id: UUID(),
            name: "Acme",
            rootPathBookmark: nil,
            rootPathDisplay: "/tmp/acme",
            archivedAt: nil,
            createdAt: now,
            updatedAt: now,
            defaultContextPath: "PROJECT_CONTEXT.md",
            color: nil
        )
        let note = Note(
            id: UUID(),
            projectId: project.id,
            title: "Planning",
            body: """
            - Update the board to support tag filters for large projects
            - Confirm whether backend search needs a new endpoint
            """,
            meetingAt: now,
            attendees: "Alice, Bob",
            tags: ["planning"],
            createdAt: now,
            updatedAt: now,
            finalizedAt: nil
        )
        let engine = OfflineTicketExtractionEngine()

        let draft = try await engine.extract(
            note: note,
            project: project,
            projectContext: nil,
            options: ExtractionOptions(granularity: .medium, maxTickets: 8)
        )

        XCTAssertFalse(draft.drafts.isEmpty)
        XCTAssertTrue(draft.drafts.allSatisfy { $0.sourceExcerpts.isEmpty == false })
        XCTAssertEqual(draft.noteId, note.id)
    }
}
