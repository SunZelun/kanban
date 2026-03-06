import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct TicketDetailView: View {
    @ObservedObject var store: WorkspaceStore
    let ticketID: UUID
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let ticket = store.ticketBinding(id: ticketID) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(ticket.wrappedValue.title.ifEmpty("Untitled Ticket"))
                                .font(.title.bold())
                            Text("Prompt export and traceability stay local to this project.")
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Menu {
                            ForEach(PromptTemplateKind.allCases) { kind in
                                Button(kind.title) {
                                    copyPrompt(kind)
                                }
                            }
                        } label: {
                            Label("Copy Prompt", systemImage: "doc.on.doc")
                        }

                        Button {
                            duplicateTicket()
                        } label: {
                            Label("Duplicate", systemImage: "plus.square.on.square")
                        }

                        Button {
                            exportMarkdown()
                        } label: {
                            Label("Export Markdown", systemImage: "square.and.arrow.up")
                        }

                        Button("Done") {
                            dismiss()
                        }
                        .buttonStyle(.borderedProminent)
                    }

                    GroupBox {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Picker("Status", selection: ticket.status) {
                                    ForEach(BoardStatus.allCases) { status in
                                        Text(status.title).tag(status)
                                    }
                                }

                                Picker("Priority", selection: ticket.priority) {
                                    ForEach(TicketPriority.allCases) { priority in
                                        Text(priority.rawValue).tag(priority)
                                    }
                                }

                                TextField("Effort", text: optionalString(ticket.effort))
                            }

                            TextField("Title", text: ticket.title)
                                .textFieldStyle(.roundedBorder)

                            VStack(alignment: .leading, spacing: 8) {
                                Text("Problem")
                                    .font(.headline)
                                TextEditor(text: ticket.problem)
                                    .frame(minHeight: 100)
                                    .editorStyle()
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text("Proposal")
                                    .font(.headline)
                                TextEditor(text: ticket.proposal)
                                    .frame(minHeight: 120)
                                    .editorStyle()
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text("Acceptance Criteria")
                                    .font(.headline)
                                TextEditor(text: lineSeparated(ticket.acceptanceCriteria))
                                    .frame(minHeight: 120)
                                    .editorStyle()
                            }

                            HStack(alignment: .top, spacing: 16) {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Tags")
                                        .font(.headline)
                                    TextField("Comma-separated tags", text: commaSeparated(ticket.tags))
                                        .textFieldStyle(.roundedBorder)
                                }

                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Questions")
                                        .font(.headline)
                                    TextEditor(text: lineSeparated(ticket.questions))
                                        .frame(minHeight: 120)
                                        .editorStyle()
                                }

                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Assumptions")
                                        .font(.headline)
                                    TextEditor(text: lineSeparated(ticket.assumptions))
                                        .frame(minHeight: 120)
                                        .editorStyle()
                                }
                            }
                        }
                    } label: {
                        Label("Ticket Detail", systemImage: "square.text.square")
                    }

                    GroupBox {
                        VStack(alignment: .leading, spacing: 12) {
                            if store.ticketSources(for: ticketID).isEmpty {
                                Text("No note excerpts linked yet.")
                                    .foregroundStyle(.secondary)
                            } else {
                                ForEach(store.ticketSources(for: ticketID)) { source in
                                    HStack(alignment: .top, spacing: 12) {
                                        Image(systemName: "quote.opening")
                                            .foregroundStyle(.secondary)
                                        VStack(alignment: .leading, spacing: 6) {
                                            Text(source.excerpt)
                                                .textSelection(.enabled)
                                            Button("Open Source Note") {
                                                store.openNote(source.noteId)
                                                dismiss()
                                            }
                                            .buttonStyle(.link)
                                        }
                                        Spacer()
                                    }
                                    .padding(12)
                                    .background(.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                                }
                            }
                        }
                    } label: {
                        Label("Traceability", systemImage: "link")
                    }
                }
                .padding(24)
            }
            .frame(minWidth: 900, minHeight: 760)
        } else {
            ContentUnavailableView("Ticket Missing", systemImage: "exclamationmark.triangle")
        }
    }

    private func copyPrompt(_ kind: PromptTemplateKind) {
        guard let prompt = store.prompt(for: ticketID, kind: kind) else {
            store.activeError = AppErrorState(title: "Prompt Not Available", message: "The ticket or template could not be found.")
            return
        }

        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(prompt, forType: .string)
    }

    private func duplicateTicket() {
        store.duplicateTicket(ticketID)
    }

    private func exportMarkdown() {
        guard let markdown = store.ticketMarkdown(for: ticketID), let ticket = store.ticket(for: ticketID) else {
            store.activeError = AppErrorState(title: "Export Failed", message: "The ticket could not be exported.")
            return
        }

        do {
            let markdownType = UTType(filenameExtension: "md") ?? .plainText
            try SavePanelWriter.writeString(
                markdown,
                suggestedName: "\(ticket.title.slugified()).md",
                contentType: markdownType
            )
        } catch {
            store.activeError = AppErrorState(title: "Export Failed", message: error.localizedDescription)
        }
    }

    private func commaSeparated(_ binding: Binding<[String]>) -> Binding<String> {
        Binding(
            get: { binding.wrappedValue.joined(separator: ", ") },
            set: { binding.wrappedValue = Array.fromCommaSeparated($0) }
        )
    }

    private func lineSeparated(_ binding: Binding<[String]>) -> Binding<String> {
        Binding(
            get: { binding.wrappedValue.joined(separator: "\n") },
            set: { binding.wrappedValue = Array.fromLineSeparated($0) }
        )
    }

    private func optionalString(_ binding: Binding<String?>) -> Binding<String> {
        Binding(
            get: { binding.wrappedValue ?? "" },
            set: { binding.wrappedValue = $0.trimmed().isEmpty ? nil : $0.trimmed() }
        )
    }
}

extension View {
    func editorStyle() -> some View {
        padding(8)
            .background(.background, in: RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
            )
    }
}
