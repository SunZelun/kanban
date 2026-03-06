# Data model (storage contract)

This describes the logical data model. The implementation may use SwiftData/Core Data, but these entities and relationships should remain stable.

## Entity: Project
- `id` (UUID)
- `name` (string)
- `rootPathBookmark` (blob/string; security-scoped bookmark to the project root folder)
- `rootPathDisplay` (string; last-known path for UI)
- `archivedAt` (datetime, optional)
- `createdAt` (datetime)
- `updatedAt` (datetime)
- `defaultContextPath` (string, optional; default `PROJECT_CONTEXT.md` relative to root)
- `color` (optional)

Relationships:
- Project 1—N Notes
- Project 1—N Tickets

## Entity: Note
Represents meeting notes or any captured discussion tied to a project.

- `id` (UUID)
- `projectId` (FK)
- `title` (string)
- `body` (string; plain text or Markdown)
- `meetingAt` (datetime)
- `attendees` (string, optional; freeform or newline-separated)
- `tags` (string array, optional)
- `createdAt` (datetime)
- `updatedAt` (datetime)
- `finalizedAt` (datetime, optional; P1)

Relationships:
- Note 1—N TicketSources (optional; for traceability)

## Entity: Ticket
- `id` (UUID)
- `projectId` (FK)
- `status` (enum: `backlog`, `doing`, `blocked`, `done`)
- `title` (string)
- `problem` (string; “why”)
- `proposal` (string; “what”)
- `acceptanceCriteria` (string array)
- `priority` (enum or string; e.g., `P0/P1/P2/P3`)
- `effort` (optional; e.g., `S/M/L`)
- `tags` (string array, optional)
- `createdAt` (datetime)
- `updatedAt` (datetime)

Relationships:
- Ticket 1—N TicketSources (traceability)

## Entity: TicketSource
Traceability link back to the exact note and excerpt that produced the ticket.

- `id` (UUID)
- `ticketId` (FK)
- `noteId` (FK)
- `excerpt` (string; short snippet)
- `createdAt` (datetime)

Notes:
- Keep excerpts short and user-visible; do not store hidden embeddings or indexes in P0.

## Entity: PromptTemplate (P0 minimal)
Used to generate “Copy Prompt” text deterministically from a ticket (+ optional context file content).

- `id` (UUID)
- `name` (string; e.g., “Implementation Prompt”)
- `template` (string; supports placeholder variables)
- `createdAt` (datetime)
- `updatedAt` (datetime)

## Entity: LLMJob (recommended even in P0)
Tracks asynchronous LLM work so note capture never blocks on network calls.

- `id` (UUID)
- `type` (enum: `extractTickets`)
- `projectId` (FK)
- `noteId` (FK)
- `status` (enum: `queued`, `running`, `succeeded`, `failed`, `canceled`)
- `requestSummary` (string; no sensitive content)
- `errorMessage` (string, optional)
- `createdAt` (datetime)
- `updatedAt` (datetime)

## Data storage notes
- Store app data under `~/Library/Application Support/<AppName>/` by default.
- Keep “export format” stable and human-readable (Markdown or JSON).

