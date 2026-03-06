import SwiftUI

struct DraftReviewView: View {
    @ObservedObject var store: WorkspaceStore
    let initialDraft: ExtractionDraft
    @Environment(\.dismiss) private var dismiss

    @State private var workingDraft: ExtractionDraft
    @State private var selectedDraftID: UUID?
    @State private var filter: DraftFilter = .all
    @State private var isShowingRawResponse = false

    init(store: WorkspaceStore, initialDraft: ExtractionDraft) {
        self.store = store
        self.initialDraft = initialDraft
        _workingDraft = State(initialValue: initialDraft)
        _selectedDraftID = State(initialValue: initialDraft.drafts.first?.id)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Draft Review")
                        .font(.largeTitle.bold())
                    Text("Accept, reject, edit, or merge the extracted ticket drafts before adding them to Backlog.")
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Picker("Filter", selection: $filter) {
                    ForEach(DraftFilter.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 340)

                Menu("Merge Selected Into") {
                    if let selectedDraftID {
                        ForEach(workingDraft.drafts.filter { $0.id != selectedDraftID }) { draft in
                            Button(draft.title.ifEmpty("Untitled Draft")) {
                                mergeSelected(into: draft.id)
                            }
                        }
                    }
                }
                .disabled(workingDraft.drafts.count < 2 || selectedDraftID == nil)

                Button("View Raw Response") {
                    isShowingRawResponse = true
                }
                .disabled((workingDraft.rawResponse ?? "").isEmpty)

                Button("Cancel") {
                    store.draftReview = nil
                    dismiss()
                }

                Button("Apply Accepted") {
                    store.applyDrafts(workingDraft)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(acceptedDraftCount == 0)
            }
            .padding(24)

            Divider()

            HSplitView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("\(filteredDrafts.count) Draft\(filteredDrafts.count == 1 ? "" : "s")")
                        .font(.headline)

                    List(selection: $selectedDraftID) {
                        ForEach(filteredDrafts) { draft in
                            DraftListRow(draft: draft)
                                .tag(draft.id)
                        }
                    }
                    .listStyle(.sidebar)
                }
                .frame(minWidth: 300, idealWidth: 320)
                .padding(20)

                if let selectedDraft = selectedDraftBinding {
                    DraftEditor(draft: selectedDraft)
                        .padding(20)
                } else {
                    ContentUnavailableView("Select a Draft", systemImage: "checklist")
                }
            }
        }
        .frame(minWidth: 1040, minHeight: 720)
        .sheet(isPresented: $isShowingRawResponse) {
            RawResponseView(rawResponse: workingDraft.rawResponse ?? "")
        }
        .onDisappear {
            if store.draftReview?.id == initialDraft.id {
                store.draftReview = nil
            }
        }
    }

    private var acceptedDraftCount: Int {
        workingDraft.drafts.filter { $0.reviewStatus == .accepted }.count
    }

    private var filteredDrafts: [DraftTicket] {
        workingDraft.drafts.filter {
            switch filter {
            case .all:
                true
            case .unreviewed:
                $0.reviewStatus == .unreviewed
            case .accepted:
                $0.reviewStatus == .accepted
            case .rejected:
                $0.reviewStatus == .rejected
            }
        }
    }

    private var selectedDraftBinding: Binding<DraftTicket>? {
        guard let selectedDraftID else {
            return nil
        }

        guard workingDraft.drafts.contains(where: { $0.id == selectedDraftID }) else {
            return nil
        }

        return Binding(
            get: {
                self.workingDraft.drafts.first(where: { $0.id == selectedDraftID })!
            },
            set: { newValue in
                guard let index = self.workingDraft.drafts.firstIndex(where: { $0.id == selectedDraftID }) else {
                    return
                }

                self.workingDraft.drafts[index] = newValue
            }
        )
    }

    private func mergeSelected(into targetID: UUID) {
        guard
            let selectedDraftID,
            selectedDraftID != targetID,
            let selectedIndex = workingDraft.drafts.firstIndex(where: { $0.id == selectedDraftID }),
            let targetIndex = workingDraft.drafts.firstIndex(where: { $0.id == targetID })
        else {
            return
        }

        let selected = workingDraft.drafts[selectedIndex]
        var target = workingDraft.drafts[targetIndex]

        target.problem = [target.problem, selected.problem].filter { $0.trimmed().isEmpty == false }.joined(separator: "\n\n")
        target.proposal = [target.proposal, selected.proposal].filter { $0.trimmed().isEmpty == false }.joined(separator: "\n\n")
        target.acceptanceCriteria = Array(Set(target.acceptanceCriteria + selected.acceptanceCriteria)).sorted()
        target.tags = Array(Set(target.tags + selected.tags)).sorted()
        target.questions = Array(Set(target.questions + selected.questions)).sorted()
        target.assumptions = Array(Set(target.assumptions + selected.assumptions)).sorted()
        target.sourceExcerpts = Array(Set(target.sourceExcerpts + selected.sourceExcerpts))
        target.reviewStatus = target.reviewStatus == .accepted || selected.reviewStatus == .accepted ? .accepted : target.reviewStatus

        workingDraft.drafts[targetIndex] = target
        workingDraft.drafts.remove(at: selectedIndex)
        self.selectedDraftID = targetID
    }
}

private enum DraftFilter: String, CaseIterable, Identifiable {
    case all
    case unreviewed
    case accepted
    case rejected

    var id: String { rawValue }

    var title: String {
        rawValue.capitalized
    }
}

private struct DraftListRow: View {
    let draft: DraftTicket

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(draft.title.ifEmpty("Untitled Draft"))
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                Text(draft.priority.rawValue)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.secondary.opacity(0.12), in: Capsule())
            }

            Text(draft.reviewStatus.title)
                .font(.caption)
                .foregroundStyle(statusColor)

            Text(draft.proposal)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(.vertical, 4)
    }

    private var statusColor: Color {
        switch draft.reviewStatus {
        case .accepted: .green
        case .rejected: .red
        case .unreviewed: .secondary
        }
    }
}

private struct DraftEditor: View {
    @Binding var draft: DraftTicket

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    TextField("Draft title", text: $draft.title)
                        .textFieldStyle(.roundedBorder)

                    Picker("Review", selection: $draft.reviewStatus) {
                        ForEach(DraftReviewStatus.allCases) { status in
                            Text(status.title).tag(status)
                        }
                    }
                    .frame(width: 160)
                }

                HStack {
                    Picker("Priority", selection: $draft.priority) {
                        ForEach(TicketPriority.allCases) { priority in
                            Text(priority.rawValue).tag(priority)
                        }
                    }

                    TextField("Effort", text: optionalString($draft.effort))
                    TextField("Tags", text: commaSeparated($draft.tags))
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Problem")
                        .font(.headline)
                    TextEditor(text: $draft.problem)
                        .frame(minHeight: 90)
                        .editorStyle()
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Proposal")
                        .font(.headline)
                    TextEditor(text: $draft.proposal)
                        .frame(minHeight: 110)
                        .editorStyle()
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Acceptance Criteria")
                        .font(.headline)
                    TextEditor(text: lineSeparated($draft.acceptanceCriteria))
                        .frame(minHeight: 110)
                        .editorStyle()
                }

                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Questions")
                            .font(.headline)
                        TextEditor(text: lineSeparated($draft.questions))
                            .frame(minHeight: 110)
                            .editorStyle()
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Assumptions")
                            .font(.headline)
                        TextEditor(text: lineSeparated($draft.assumptions))
                            .frame(minHeight: 110)
                            .editorStyle()
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Source Excerpts")
                        .font(.headline)
                    TextEditor(text: lineSeparated($draft.sourceExcerpts))
                        .frame(minHeight: 120)
                        .editorStyle()
                }
            }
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

private struct RawResponseView: View {
    let rawResponse: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Raw Response")
                    .font(.title2.bold())
                Spacer()
                Button("Done") {
                    dismiss()
                }
            }

            TextEditor(text: .constant(rawResponse))
                .font(.body.monospaced())
                .editorStyle()
        }
        .padding(24)
        .frame(minWidth: 760, minHeight: 520)
    }
}
