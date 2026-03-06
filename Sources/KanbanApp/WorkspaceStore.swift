import Foundation
import SwiftUI

@MainActor
final class WorkspaceStore: ObservableObject {
    @Published private(set) var snapshot: WorkspaceSnapshot
    @Published var selectedProjectID: UUID?
    @Published var selectedNoteID: UUID?
    @Published var selectedSection: ProjectSection = .board
    @Published var presentedTicketID: UUID?
    @Published var draftReview: ExtractionDraft?
    @Published var projectSearchText = ""
    @Published var noteSearchText = ""
    @Published var showArchivedProjects = false
    @Published var activeError: AppErrorState?

    private let persistence: WorkspacePersistence
    private let extractor: any TicketExtractionEngine

    init(
        persistence: WorkspacePersistence = WorkspacePersistence(),
        extractor: any TicketExtractionEngine = OfflineTicketExtractionEngine()
    ) {
        self.persistence = persistence
        self.extractor = extractor
        self.snapshot = persistence.load()
        self.selectedProjectID = snapshot.projects.sorted(by: Self.projectSorter).first?.id
    }

    var storageDirectory: URL {
        persistence.baseDirectory
    }

    var projects: [Project] {
        snapshot.projects.sorted(by: Self.projectSorter)
    }

    var visibleProjects: [Project] {
        projects.filter { project in
            let archiveMatch = showArchivedProjects || project.isArchived == false
            let searchMatch = projectSearchText.trimmed().isEmpty || project.name.localizedCaseInsensitiveContains(projectSearchText) || project.rootPathDisplay.localizedCaseInsensitiveContains(projectSearchText)
            return archiveMatch && searchMatch
        }
    }

    var selectedProject: Project? {
        guard let selectedProjectID else {
            return visibleProjects.first ?? projects.first
        }

        return project(for: selectedProjectID)
    }

    func project(for id: UUID) -> Project? {
        snapshot.projects.first(where: { $0.id == id })
    }

    func note(for id: UUID) -> Note? {
        snapshot.notes.first(where: { $0.id == id })
    }

    func ticket(for id: UUID) -> Ticket? {
        snapshot.tickets.first(where: { $0.id == id })
    }

    func notes(for projectID: UUID) -> [Note] {
        snapshot.notes
            .filter { $0.projectId == projectID }
            .filter {
                noteSearchText.trimmed().isEmpty
                    || $0.displayTitle.localizedCaseInsensitiveContains(noteSearchText)
                    || $0.body.localizedCaseInsensitiveContains(noteSearchText)
            }
            .sorted {
                if $0.updatedAt == $1.updatedAt {
                    return $0.createdAt > $1.createdAt
                }

                return $0.updatedAt > $1.updatedAt
            }
    }

    func tickets(for projectID: UUID, status: BoardStatus? = nil) -> [Ticket] {
        snapshot.tickets
            .filter { $0.projectId == projectID }
            .filter { status == nil || $0.status == status }
            .sorted {
                if $0.status == $1.status {
                    return $0.sortOrder < $1.sortOrder
                }

                return $0.createdAt < $1.createdAt
            }
    }

    func ticketSources(for ticketID: UUID) -> [TicketSource] {
        snapshot.ticketSources.filter { $0.ticketId == ticketID }
    }

    func lastActivity(for project: Project) -> Date? {
        let noteDates = snapshot.notes.filter { $0.projectId == project.id }.map(\.updatedAt)
        let ticketDates = snapshot.tickets.filter { $0.projectId == project.id }.map(\.updatedAt)
        return (noteDates + ticketDates + [project.updatedAt]).max()
    }

    func missingFolder(for project: Project) -> Bool {
        FileManager.default.fileExists(atPath: project.rootPathDisplay) == false
    }

    func contextFileExists(for project: Project) -> Bool {
        guard let contextFileURL = project.contextFileURL else {
            return false
        }

        return FileManager.default.fileExists(atPath: contextFileURL.path)
    }

    func contextFilePath(for project: Project) -> String {
        project.contextFileURL?.path ?? URL(fileURLWithPath: project.rootPathDisplay).appending(path: "PROJECT_CONTEXT.md").path
    }

    func addProject(from url: URL) {
        let now = Date()
        let newProject = Project(
            id: UUID(),
            name: url.lastPathComponent,
            rootPathBookmark: nil,
            rootPathDisplay: url.path,
            archivedAt: nil,
            createdAt: now,
            updatedAt: now,
            defaultContextPath: "PROJECT_CONTEXT.md",
            color: nil
        )

        snapshot.projects.append(newProject)
        selectedProjectID = newProject.id
        selectedSection = .notes
        persist()
    }

    func archiveProject(_ projectID: UUID, archived: Bool) {
        guard let index = snapshot.projects.firstIndex(where: { $0.id == projectID }) else {
            return
        }

        snapshot.projects[index].archivedAt = archived ? Date() : nil
        snapshot.projects[index].updatedAt = Date()

        if archived, selectedProjectID == projectID {
            selectedProjectID = visibleProjects.first(where: { $0.id != projectID })?.id
        }

        persist()
    }

    func relinkProject(_ projectID: UUID, to url: URL) {
        guard let index = snapshot.projects.firstIndex(where: { $0.id == projectID }) else {
            return
        }

        snapshot.projects[index].rootPathDisplay = url.path
        snapshot.projects[index].updatedAt = Date()
        persist()
    }

    @discardableResult
    func createNote(in projectID: UUID) -> UUID {
        let now = Date()
        let note = Note(
            id: UUID(),
            projectId: projectID,
            title: "",
            body: "",
            meetingAt: now,
            attendees: "",
            tags: [],
            createdAt: now,
            updatedAt: now,
            finalizedAt: nil
        )

        snapshot.notes.append(note)
        touchProject(projectID)
        selectedProjectID = projectID
        selectedSection = .notes
        selectedNoteID = note.id
        persist()
        return note.id
    }

    @discardableResult
    func createTicket(in projectID: UUID) -> UUID {
        let now = Date()
        let ticket = Ticket(
            id: UUID(),
            projectId: projectID,
            status: .backlog,
            title: "New Ticket",
            problem: "",
            proposal: "",
            acceptanceCriteria: [],
            priority: .p2,
            effort: "M",
            tags: [],
            createdAt: now,
            updatedAt: now,
            questions: [],
            assumptions: [],
            sortOrder: nextSortOrder(for: projectID, status: .backlog)
        )

        snapshot.tickets.append(ticket)
        touchProject(projectID)
        selectedProjectID = projectID
        selectedSection = .board
        presentedTicketID = ticket.id
        persist()
        return ticket.id
    }

    func duplicateTicket(_ ticketID: UUID) {
        guard let original = ticket(for: ticketID) else {
            return
        }

        let now = Date()
        var duplicate = original
        duplicate = Ticket(
            id: UUID(),
            projectId: original.projectId,
            status: original.status,
            title: "\(original.title) Copy",
            problem: original.problem,
            proposal: original.proposal,
            acceptanceCriteria: original.acceptanceCriteria,
            priority: original.priority,
            effort: original.effort,
            tags: original.tags,
            createdAt: now,
            updatedAt: now,
            questions: original.questions,
            assumptions: original.assumptions,
            sortOrder: nextSortOrder(for: original.projectId, status: original.status)
        )

        snapshot.tickets.append(duplicate)

        let sources = ticketSources(for: ticketID).map {
            TicketSource(
                id: UUID(),
                ticketId: duplicate.id,
                noteId: $0.noteId,
                excerpt: $0.excerpt,
                createdAt: now
            )
        }
        snapshot.ticketSources.append(contentsOf: sources)

        touchProject(original.projectId)
        presentedTicketID = duplicate.id
        persist()
    }

    func noteBinding(id: UUID) -> Binding<Note>? {
        guard note(for: id) != nil else {
            return nil
        }

        return Binding(
            get: { [weak self] in
                guard let self, let note = self.note(for: id) else {
                    return Note(
                        id: id,
                        projectId: UUID(),
                        title: "",
                        body: "",
                        meetingAt: Date(),
                        attendees: "",
                        tags: [],
                        createdAt: Date(),
                        updatedAt: Date(),
                        finalizedAt: nil
                    )
                }

                return note
            },
            set: { [weak self] newValue in
                guard let self, let index = self.snapshot.notes.firstIndex(where: { $0.id == id }) else {
                    return
                }

                var updated = newValue
                updated.updatedAt = Date()
                self.snapshot.notes[index] = updated
                self.touchProject(updated.projectId)
                self.persist()
            }
        )
    }

    func ticketBinding(id: UUID) -> Binding<Ticket>? {
        guard ticket(for: id) != nil else {
            return nil
        }

        return Binding(
            get: { [weak self] in
                guard let self, let ticket = self.ticket(for: id) else {
                    return Ticket(
                        id: id,
                        projectId: UUID(),
                        status: .backlog,
                        title: "",
                        problem: "",
                        proposal: "",
                        acceptanceCriteria: [],
                        priority: .p2,
                        effort: nil,
                        tags: [],
                        createdAt: Date(),
                        updatedAt: Date(),
                        questions: [],
                        assumptions: [],
                        sortOrder: 0
                    )
                }

                return ticket
            },
            set: { [weak self] newValue in
                guard let self, let index = self.snapshot.tickets.firstIndex(where: { $0.id == id }) else {
                    return
                }

                var updated = newValue
                updated.updatedAt = Date()
                self.snapshot.tickets[index] = updated
                self.touchProject(updated.projectId)
                self.persist()
            }
        )
    }

    func templateBinding(kind: PromptTemplateKind) -> Binding<PromptTemplate>? {
        guard snapshot.promptTemplates.first(where: { $0.kind == kind }) != nil else {
            return nil
        }

        return Binding(
            get: { [weak self] in
                self?.snapshot.promptTemplates.first(where: { $0.kind == kind }) ?? PromptTemplate.defaults.first(where: { $0.kind == kind })!
            },
            set: { [weak self] newValue in
                guard let self, let index = self.snapshot.promptTemplates.firstIndex(where: { $0.kind == kind }) else {
                    return
                }

                var updated = newValue
                updated.updatedAt = Date()
                self.snapshot.promptTemplates[index] = updated
                self.persist()
            }
        )
    }

    func moveTicket(ticketID: UUID, to status: BoardStatus, before beforeTicketID: UUID?) {
        guard let movingTicket = ticket(for: ticketID) else {
            return
        }

        let projectID = movingTicket.projectId
        let sourceStatus = movingTicket.status

        var targetIDs = tickets(for: projectID, status: status).map(\.id).filter { $0 != ticketID }
        if let beforeTicketID, let targetIndex = targetIDs.firstIndex(of: beforeTicketID) {
            targetIDs.insert(ticketID, at: targetIndex)
        } else {
            targetIDs.append(ticketID)
        }

        if sourceStatus != status {
            let sourceIDs = tickets(for: projectID, status: sourceStatus).map(\.id).filter { $0 != ticketID }
            applyStatusAndOrder(sourceIDs, status: sourceStatus)
        }

        applyStatusAndOrder(targetIDs, status: status)
        touchProject(projectID)
        persist()
    }

    func applyDrafts(_ draft: ExtractionDraft) {
        let accepted = draft.drafts.filter { $0.reviewStatus == .accepted }
        guard accepted.isEmpty == false else {
            activeError = AppErrorState(title: "Nothing Applied", message: "Mark at least one draft as accepted before applying it to the board.")
            return
        }

        let now = Date()
        for acceptedDraft in accepted {
            let ticket = Ticket(
                id: UUID(),
                projectId: draft.projectId,
                status: .backlog,
                title: acceptedDraft.title,
                problem: acceptedDraft.problem,
                proposal: acceptedDraft.proposal,
                acceptanceCriteria: acceptedDraft.acceptanceCriteria,
                priority: acceptedDraft.priority,
                effort: acceptedDraft.effort,
                tags: acceptedDraft.tags,
                createdAt: now,
                updatedAt: now,
                questions: acceptedDraft.questions,
                assumptions: acceptedDraft.assumptions,
                sortOrder: nextSortOrder(for: draft.projectId, status: .backlog)
            )

            snapshot.tickets.append(ticket)
            snapshot.ticketSources.append(contentsOf: acceptedDraft.sourceExcerpts.map {
                TicketSource(
                    id: UUID(),
                    ticketId: ticket.id,
                    noteId: draft.noteId,
                    excerpt: $0,
                    createdAt: now
                )
            })
        }

        touchProject(draft.projectId)
        selectedProjectID = draft.projectId
        selectedSection = .board
        self.draftReview = nil
        persist()
    }

    func prompt(for ticketID: UUID, kind: PromptTemplateKind) -> String? {
        guard
            let ticket = ticket(for: ticketID),
            let project = project(for: ticket.projectId),
            let template = snapshot.promptTemplates.first(where: { $0.kind == kind })
        else {
            return nil
        }

        return PromptRenderer.render(
            template: template,
            project: project,
            ticket: ticket,
            sources: ticketSources(for: ticketID),
            projectContext: readProjectContext(for: project)
        )
    }

    func exportData(for projectID: UUID) throws -> Data {
        guard let project = project(for: projectID) else {
            throw ExportError.projectNotFound
        }

        let bundle = ProjectExportBundle(
            version: 1,
            exportedAt: Date(),
            project: project,
            notes: snapshot.notes.filter { $0.projectId == projectID },
            tickets: snapshot.tickets.filter { $0.projectId == projectID },
            ticketSources: snapshot.ticketSources.filter { source in
                snapshot.tickets.contains { $0.id == source.ticketId && $0.projectId == projectID }
            },
            jobs: snapshot.jobs.filter { $0.projectId == projectID }
        )

        return try JSONEncoder.workspace.encode(bundle)
    }

    func ticketMarkdown(for ticketID: UUID) -> String? {
        guard let ticket = ticket(for: ticketID) else {
            return nil
        }

        let sources = ticketSources(for: ticketID).map(\.excerpt).bulletedList(defaultText: "None")

        return """
        # \(ticket.title)

        - Status: \(ticket.status.title)
        - Priority: \(ticket.priority.rawValue)
        - Effort: \(ticket.effort ?? "Unknown")
        - Tags: \(ticket.tags.joinedList())

        ## Problem
        \(ticket.problem.ifEmpty("None"))

        ## Proposal
        \(ticket.proposal.ifEmpty("None"))

        ## Acceptance Criteria
        \(ticket.acceptanceCriteria.bulletedList(defaultText: "None"))

        ## Questions
        \(ticket.questions.bulletedList(defaultText: "None"))

        ## Assumptions
        \(ticket.assumptions.bulletedList(defaultText: "None"))

        ## Source Excerpts
        \(sources)
        """
    }

    func openNote(_ noteID: UUID) {
        guard let note = note(for: noteID) else {
            return
        }

        selectedProjectID = note.projectId
        selectedSection = .notes
        selectedNoteID = noteID
        presentedTicketID = nil
    }

    func extractTickets(
        from noteID: UUID,
        includeContext: Bool,
        granularity: Granularity
    ) async {
        guard
            let note = note(for: noteID),
            let project = project(for: note.projectId)
        else {
            return
        }

        let now = Date()
        let job = LLMJob(
            id: UUID(),
            type: .extractTickets,
            projectId: project.id,
            noteId: note.id,
            status: .queued,
            requestSummary: "Granularity: \(granularity.rawValue); includeContext: \(includeContext)",
            errorMessage: nil,
            createdAt: now,
            updatedAt: now
        )
        snapshot.jobs.append(job)
        persist()
        updateJob(job.id, status: .running, message: nil)

        do {
            let draft = try await extractor.extract(
                note: note,
                project: project,
                projectContext: includeContext ? readProjectContext(for: project) : nil,
                options: ExtractionOptions(
                    granularity: granularity,
                    maxTickets: granularity.defaultMaxTickets
                )
            )

            draftReview = draft
            updateJob(job.id, status: .succeeded, message: nil)
        } catch {
            updateJob(job.id, status: .failed, message: error.localizedDescription)
            activeError = AppErrorState(
                title: "Ticket Extraction Failed",
                message: error.localizedDescription
            )
        }
    }

    private func updateJob(_ jobID: UUID, status: LLMJobStatus, message: String?) {
        guard let index = snapshot.jobs.firstIndex(where: { $0.id == jobID }) else {
            return
        }

        snapshot.jobs[index].status = status
        snapshot.jobs[index].errorMessage = message
        snapshot.jobs[index].updatedAt = Date()
        persist()
    }

    private func applyStatusAndOrder(_ ids: [UUID], status: BoardStatus) {
        for (index, id) in ids.enumerated() {
            guard let ticketIndex = snapshot.tickets.firstIndex(where: { $0.id == id }) else {
                continue
            }

            snapshot.tickets[ticketIndex].status = status
            snapshot.tickets[ticketIndex].sortOrder = index
            snapshot.tickets[ticketIndex].updatedAt = Date()
        }
    }

    private func nextSortOrder(for projectID: UUID, status: BoardStatus) -> Int {
        tickets(for: projectID, status: status).count
    }

    private func readProjectContext(for project: Project) -> String? {
        guard let contextFileURL = project.contextFileURL else {
            return nil
        }

        return try? String(contentsOf: contextFileURL, encoding: .utf8)
    }

    private func touchProject(_ projectID: UUID) {
        guard let index = snapshot.projects.firstIndex(where: { $0.id == projectID }) else {
            return
        }

        snapshot.projects[index].updatedAt = Date()
    }

    private func persist() {
        do {
            try persistence.save(snapshot)
        } catch {
            activeError = AppErrorState(
                title: "Save Failed",
                message: error.localizedDescription
            )
        }
    }

    private static func projectSorter(_ lhs: Project, _ rhs: Project) -> Bool {
        if lhs.isArchived != rhs.isArchived {
            return lhs.isArchived == false
        }

        return lhs.updatedAt > rhs.updatedAt
    }
}

extension WorkspaceStore {
    enum ExportError: LocalizedError {
        case projectNotFound

        var errorDescription: String? {
            switch self {
            case .projectNotFound:
                "The selected project could not be found."
            }
        }
    }
}
