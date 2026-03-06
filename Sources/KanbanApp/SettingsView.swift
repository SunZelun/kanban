import SwiftUI

struct SettingsView: View {
    @ObservedObject var store: WorkspaceStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Settings")
                            .font(.largeTitle.bold())
                        Text("Prompt templates and local-first storage live here.")
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button("Done") {
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                }

                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        LabeledContent("Storage Directory") {
                            Text(store.storageDirectory.path)
                                .textSelection(.enabled)
                        }
                        LabeledContent("Extraction Mode") {
                            Text("Offline heuristic drafts")
                        }
                        Text("The app architecture already isolates extraction behind `TicketExtractionEngine`, so an internal company model client can replace the offline engine later without changing the UI flow.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } label: {
                    Label("Runtime", systemImage: "externaldrive")
                }

                GroupBox {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Available placeholders: `{{project_name}}`, `{{ticket_title}}`, `{{ticket_problem}}`, `{{ticket_proposal}}`, `{{ticket_acceptance_criteria}}`, `{{ticket_questions}}`, `{{ticket_assumptions}}`, `{{ticket_sources}}`, `{{project_context}}`.")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if let implementation = store.templateBinding(kind: .implementation) {
                            TemplateEditor(title: implementation.wrappedValue.name, template: implementation)
                        }

                        if let clarifying = store.templateBinding(kind: .clarifyingQuestions) {
                            TemplateEditor(title: clarifying.wrappedValue.name, template: clarifying)
                        }
                    }
                } label: {
                    Label("Prompt Templates", systemImage: "text.badge.star")
                }
            }
            .padding(24)
        }
        .frame(minWidth: 880, minHeight: 720)
    }
}

private struct TemplateEditor: View {
    let title: String
    @Binding var template: PromptTemplate

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)

            TextEditor(text: $template.template)
                .font(.body.monospaced())
                .frame(minHeight: 220)
                .editorStyle()
        }
    }
}
