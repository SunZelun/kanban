import SwiftUI
import UniformTypeIdentifiers

struct ProjectWorkspaceView: View {
    @ObservedObject var store: WorkspaceStore
    let projectID: UUID
    @Binding var isShowingSettings: Bool
    @State private var isRelinkingProject = false

    var body: some View {
        if let project = store.project(for: projectID) {
            VStack(alignment: .leading, spacing: 16) {
                if store.missingFolder(for: project) {
                    MissingFolderBanner(project: project) {
                        isRelinkingProject = true
                    }
                }

                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(project.name)
                            .font(.largeTitle.bold())

                        Text(project.rootPathDisplay)
                            .foregroundStyle(.secondary)

                        if store.contextFileExists(for: project) {
                            Text("Context file available at \(store.contextFilePath(for: project))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("Optional context file missing: \(store.contextFilePath(for: project))")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }

                    Spacer()

                    HStack {
                        Button {
                            _ = store.createNote(in: project.id)
                        } label: {
                            Label("New Note", systemImage: "square.and.pencil")
                        }

                        Button {
                            _ = store.createTicket(in: project.id)
                        } label: {
                            Label("New Ticket", systemImage: "plus.rectangle.on.rectangle")
                        }

                        Button {
                            export(projectID: project.id, name: project.name)
                        } label: {
                            Label("Export", systemImage: "square.and.arrow.up")
                        }

                        Button {
                            isShowingSettings = true
                        } label: {
                            Label("Settings", systemImage: "gearshape")
                        }
                    }
                    .buttonStyle(.bordered)
                }

                Picker("Section", selection: $store.selectedSection) {
                    Text("Board").tag(ProjectSection.board)
                    Text("Notes").tag(ProjectSection.notes)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 260)

                Group {
                    switch store.selectedSection {
                    case .board:
                        BoardView(store: store, project: project)
                    case .notes:
                        NotesWorkspaceView(store: store, project: project)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(20)
            .fileImporter(
                isPresented: $isRelinkingProject,
                allowedContentTypes: [.folder],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first {
                        store.relinkProject(projectID, to: url)
                    }
                case .failure(let error):
                    store.activeError = AppErrorState(
                        title: "Could Not Relink Project",
                        message: error.localizedDescription
                    )
                }
            }
        } else {
            ContentUnavailableView("Project Missing", systemImage: "exclamationmark.triangle")
        }
    }

    private func export(projectID: UUID, name: String) {
        do {
            let data = try store.exportData(for: projectID)
            try SavePanelWriter.writeData(
                data,
                suggestedName: "\(name.slugified())-export.json",
                contentType: .json
            )
        } catch {
            store.activeError = AppErrorState(title: "Export Failed", message: error.localizedDescription)
        }
    }
}

private struct MissingFolderBanner: View {
    let project: Project
    let relinkAction: () -> Void

    var body: some View {
        HStack {
            Label("Project folder not found", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Spacer()
            Button("Relink Folder", action: relinkAction)
                .buttonStyle(.borderedProminent)
        }
        .padding()
        .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
    }
}

private struct BoardView: View {
    @ObservedObject var store: WorkspaceStore
    let project: Project

    var body: some View {
        if store.tickets(for: project.id).isEmpty {
            ContentUnavailableView(
                "No Tickets Yet",
                systemImage: "rectangle.3.group",
                description: Text("Extract tickets from a meeting note or create one manually.")
            )
        } else {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(BoardStatus.allCases) { status in
                        TicketColumnView(
                            store: store,
                            projectID: project.id,
                            status: status
                        )
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }
}

private struct TicketColumnView: View {
    @ObservedObject var store: WorkspaceStore
    let projectID: UUID
    let status: BoardStatus
    @State private var isTargeted = false

    private var tickets: [Ticket] {
        store.tickets(for: projectID, status: status)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(status.title)
                    .font(.headline)
                Spacer()
                Text("\(tickets.count)")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.secondary.opacity(0.12), in: Capsule())
            }

            if tickets.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Drop a ticket here")
                        .font(.subheadline.weight(.medium))
                    Text("Drag tickets between columns or create one from the toolbar.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background.opacity(0.8), in: RoundedRectangle(cornerRadius: 12))
            }

            ForEach(tickets) { ticket in
                TicketCardView(
                    store: store,
                    ticket: ticket,
                    sourceCount: store.ticketSources(for: ticket.id).count
                )
            }

            Spacer(minLength: 0)
        }
        .padding()
        .frame(width: 290, alignment: .top)
        .frame(minHeight: 520, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(isTargeted ? Color.accentColor.opacity(0.12) : Color.secondary.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(isTargeted ? Color.accentColor : Color.secondary.opacity(0.12), lineWidth: 1)
        )
        .dropDestination(
            for: String.self,
            action: { items, _ in
                guard
                    let item = items.first,
                    let ticketID = UUID(uuidString: item)
                else {
                    return false
                }

                store.moveTicket(ticketID: ticketID, to: status, before: nil)
                return true
            },
            isTargeted: { newValue in
                isTargeted = newValue
            }
        )
    }
}

private struct TicketCardView: View {
    @ObservedObject var store: WorkspaceStore
    let ticket: Ticket
    let sourceCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Text(ticket.title.ifEmpty("Untitled Ticket"))
                    .font(.headline)
                    .lineLimit(2)

                Spacer(minLength: 8)

                Text(ticket.priority.rawValue)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(priorityColor.opacity(0.16), in: Capsule())
            }

            if ticket.tags.isEmpty == false {
                Text(ticket.tags.joined(separator: " • "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Text(ticket.proposal.ifEmpty(ticket.problem).ifEmpty("No proposal yet"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(4)

            if sourceCount > 0 {
                Label("\(sourceCount) note source\(sourceCount == 1 ? "" : "s")", systemImage: "quote.bubble")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .onTapGesture {
            store.presentedTicketID = ticket.id
        }
        .draggable(ticket.id.uuidString)
        .dropDestination(for: String.self) { items, _ in
            guard
                let item = items.first,
                let draggedID = UUID(uuidString: item),
                draggedID != ticket.id
            else {
                return false
            }

            store.moveTicket(ticketID: draggedID, to: ticket.status, before: ticket.id)
            return true
        }
    }

    private var priorityColor: Color {
        switch ticket.priority {
        case .p0: .red
        case .p1: .orange
        case .p2: .blue
        case .p3: .gray
        }
    }
}

private struct NotesWorkspaceView: View {
    @ObservedObject var store: WorkspaceStore
    let project: Project

    var body: some View {
        HSplitView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Notes")
                        .font(.title3.bold())
                    Spacer()
                    Button {
                        _ = store.createNote(in: project.id)
                    } label: {
                        Label("New", systemImage: "plus")
                    }
                    .buttonStyle(.bordered)
                }

                TextField("Search notes", text: $store.noteSearchText)
                    .textFieldStyle(.roundedBorder)

                List(selection: $store.selectedNoteID) {
                    ForEach(store.notes(for: project.id)) { note in
                        NoteRow(note: note)
                            .tag(note.id)
                    }
                }
                .listStyle(.inset)
            }
            .frame(minWidth: 280, idealWidth: 320)

            if
                let selectedNoteID = store.selectedNoteID,
                let note = store.note(for: selectedNoteID),
                note.projectId == project.id
            {
                NoteEditorView(store: store, project: project, noteID: selectedNoteID)
            } else if let firstNote = store.notes(for: project.id).first {
                NoteEditorView(store: store, project: project, noteID: firstNote.id)
            } else {
                ContentUnavailableView(
                    "No Notes Yet",
                    systemImage: "note.text",
                    description: Text("Create a note at the start of a meeting and it will autosave locally.")
                )
            }
        }
    }
}

private struct NoteRow: View {
    let note: Note

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(note.displayTitle)
                .font(.headline)
                .lineLimit(1)

            Text(note.meetingAt.formatted(date: .abbreviated, time: .shortened))
                .font(.caption)
                .foregroundStyle(.secondary)

            if note.excerpt.isEmpty == false {
                Text(note.excerpt)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct NoteEditorView: View {
    @ObservedObject var store: WorkspaceStore
    let project: Project
    let noteID: UUID
    @State private var includeContext = false
    @State private var granularity: Granularity = .medium

    var body: some View {
        if let note = store.noteBinding(id: noteID) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center) {
                    TextField("Meeting title", text: note.title)
                        .textFieldStyle(.roundedBorder)
                        .font(.title3.weight(.semibold))

                    Button {
                        Task {
                            await store.extractTickets(
                                from: noteID,
                                includeContext: includeContext,
                                granularity: granularity
                            )
                        }
                    } label: {
                        Label("Extract Tickets", systemImage: "sparkles.rectangle.stack")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(note.wrappedValue.body.trimmed().isEmpty)
                }

                HStack {
                    Text("Autosaved \(note.wrappedValue.updatedAt.formatted(date: .omitted, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Spacer()

                    if includeContext && store.contextFileExists(for: project) == false {
                        Label("Context file missing", systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                DisclosureGroup("Meeting metadata") {
                    VStack(alignment: .leading, spacing: 12) {
                        DatePicker("Meeting time", selection: note.meetingAt)

                        TextField("Attendees", text: note.attendees, prompt: Text("Comma-separated or freeform"))
                            .textFieldStyle(.roundedBorder)

                        TextField("Tags", text: commaSeparated(note.tags), prompt: Text("e.g. backend, auth, rollout"))
                            .textFieldStyle(.roundedBorder)
                    }
                    .padding(.top, 8)
                }

                TextEditor(text: note.body)
                    .font(.body.monospaced())
                    .padding(8)
                    .background(.background, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
                    )

                HStack(spacing: 16) {
                    Toggle("Include PROJECT_CONTEXT.md", isOn: $includeContext)
                        .toggleStyle(.switch)

                    Picker("Granularity", selection: $granularity) {
                        ForEach(Granularity.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 280)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    private func commaSeparated(_ binding: Binding<[String]>) -> Binding<String> {
        Binding(
            get: { binding.wrappedValue.joined(separator: ", ") },
            set: { binding.wrappedValue = Array.fromCommaSeparated($0) }
        )
    }
}
