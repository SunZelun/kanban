# UX — Screens and flows

## UX principles
- **Meeting-first**: capture is primary; everything else is secondary.
- **Keyboard-first**: fast note entry and navigation.
- **Traceable**: users can always see why a ticket exists and which note created it.
- **Low-friction**: minimal configuration required to start.

## Information architecture
1) Projects (list)
2) Project (Kanban board + Notes tab)
3) Note (editor + “Extract tickets”)
4) Draft review (accept/edit/merge)
5) Ticket (detail + copy prompt)
6) Settings (LLM + data + templates)

## Screens

### 1) Projects list
Required elements:
- Project rows: name, path, last activity, archived badge.
- Actions:
  - Add Project (pick folder)
  - Archive/Unarchive
  - Search Projects

Empty state:
- Explain: “Add a project folder to start capturing meeting notes.”

### 2) Project view
Two primary tabs:
- **Board**: Kanban columns with tickets.
- **Notes**: note list + new note.

Board requirements:
- Columns: Backlog / Doing / Blocked / Done (P0 fixed)
- Drag and drop between columns
- Ticket cards show: title, priority, tags, source note indicator

Notes requirements:
- List with: title, timestamp, excerpt preview
- Search/filter notes
- New Note button

### 3) Note editor
Required:
- Project indicator
- Title (optional; default to “Meeting — YYYY-MM-DD HH:mm”)
- Body editor optimized for bullets (plain text/Markdown)
- Autosave indicator (subtle)
- Metadata (collapsible):
  - meeting datetime
  - attendees (freeform)
  - tags

Primary actions:
- Extract tickets (opens Draft review)

Failure states:
- If project context file is missing, show a non-blocking hint (extraction can still run without it).

### 4) Draft review (ticket extraction results)
Layout:
- Left: list of drafts (with a count + quick filters: Accepted/Rejected/Unreviewed)
- Right: detail editor for selected draft

Required actions:
- Accept / Reject
- Edit fields (title, what/why, acceptance criteria, priority, tags)
- Merge: select two drafts → merge into one (simple UI)
- Apply accepted drafts → creates tickets in Backlog

Must show:
- “Source excerpts” for each ticket (from the Note) to preserve traceability.

Error handling:
- If the LLM returns invalid JSON:
  - show “Retry” (same inputs),
  - show “View raw response” for debugging,
  - allow manual creation of tickets (don’t block).

### 5) Ticket detail
Required:
- Status (column)
- Title
- Problem (why)
- Proposal (what)
- Acceptance criteria checklist
- Priority + tags
- Source notes/excerpts list (with deep link to the note)

Primary action:
- Copy Prompt (choose template: Implementation / Clarifying Questions)

Secondary actions:
- Move status, duplicate ticket, export ticket as markdown.

### 6) Settings
P0:
- LLM integration status (via internal library)
- Default prompt templates (view/edit)
- Data export location

P1:
- Per-project templates
- Optional privacy toggles (e.g., “Exclude context file by default”)

## Keyboard shortcuts (targets)
- `⌘N`: new note (in current project)
- `⌘F`: search within current view
- `⌘K`: global search (P1)
- `⌘↩`: extract tickets (from note)
- `⌘⇧C`: copy prompt (from ticket)

## Accessibility requirements
- All actions reachable via keyboard.
- Clear focus states for drag/drop and list navigation.
- VoiceOver labels for buttons and form fields.

