import SwiftUI

struct RootView: View {
    @ObservedObject var store: WorkspaceStore
    @State private var isShowingSettings = false

    var body: some View {
        NavigationSplitView {
            SidebarView(store: store)
        } detail: {
            if let project = store.selectedProject {
                ProjectWorkspaceView(
                    store: store,
                    projectID: project.id,
                    isShowingSettings: $isShowingSettings
                )
            } else {
                ContentUnavailableView(
                    "No Project Selected",
                    systemImage: "folder.badge.plus",
                    description: Text("Add a project folder to start capturing meeting notes and turning them into tickets.")
                )
            }
        }
        .frame(minWidth: 1220, minHeight: 780)
        .sheet(isPresented: $isShowingSettings) {
            SettingsView(store: store)
        }
        .sheet(item: draftBinding) { draft in
            DraftReviewView(store: store, initialDraft: draft)
        }
        .sheet(item: presentedTicketBinding) { identifiedTicket in
            TicketDetailView(store: store, ticketID: identifiedTicket.id)
        }
        .alert(item: $store.activeError) { error in
            Alert(
                title: Text(error.title),
                message: Text(error.message),
                dismissButton: .default(Text("OK"))
            )
        }
    }

    private var draftBinding: Binding<ExtractionDraft?> {
        Binding(
            get: { store.draftReview },
            set: { store.draftReview = $0 }
        )
    }

    private var presentedTicketBinding: Binding<IdentifiedUUID?> {
        Binding(
            get: { store.presentedTicketID.map(IdentifiedUUID.init) },
            set: { store.presentedTicketID = $0?.id }
        )
    }
}
