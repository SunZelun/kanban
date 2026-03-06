import SwiftUI
import UniformTypeIdentifiers

struct SidebarView: View {
    @ObservedObject var store: WorkspaceStore
    @State private var isImportingProject = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Projects")
                        .font(.title2.bold())
                    Text("Meeting capture stays local-first.")
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    isImportingProject = true
                } label: {
                    Label("Add Project", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
            }

            TextField("Search projects", text: $store.projectSearchText)
                .textFieldStyle(.roundedBorder)

            Toggle("Show archived projects", isOn: $store.showArchivedProjects)
                .toggleStyle(.switch)

            List(selection: $store.selectedProjectID) {
                ForEach(store.visibleProjects) { project in
                    ProjectRow(
                        project: project,
                        lastActivity: store.lastActivity(for: project),
                        missingFolder: store.missingFolder(for: project)
                    )
                    .tag(project.id)
                    .contextMenu {
                        Button(project.isArchived ? "Unarchive" : "Archive") {
                            store.archiveProject(project.id, archived: project.isArchived == false)
                        }
                    }
                }
            }
            .listStyle(.sidebar)

            if store.visibleProjects.isEmpty {
                ContentUnavailableView(
                    "No Projects",
                    systemImage: "folder",
                    description: Text("Add a project folder to start capturing meeting notes.")
                )
            }
        }
        .padding()
        .fileImporter(
            isPresented: $isImportingProject,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    store.addProject(from: url)
                }
            case .failure(let error):
                store.activeError = AppErrorState(
                    title: "Could Not Add Project",
                    message: error.localizedDescription
                )
            }
        }
    }
}

private struct ProjectRow: View {
    let project: Project
    let lastActivity: Date?
    let missingFolder: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.accentColor.opacity(0.15))
                    .frame(width: 36, height: 36)
                Image(systemName: missingFolder ? "folder.badge.questionmark" : "folder")
                    .foregroundStyle(missingFolder ? Color.orange : Color.accentColor)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(project.name)
                        .font(.headline)
                        .lineLimit(1)

                    if project.isArchived {
                        Text("Archived")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.gray.opacity(0.15), in: Capsule())
                    }
                }

                Text(project.rootPathDisplay)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                if let lastActivity {
                    Text("Updated \(lastActivity.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
