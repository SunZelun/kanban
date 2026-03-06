# PRD — Project Meeting Memory + Kanban (macOS)

## 1) Summary
In a multi-project role (5–7 active projects), a large amount of important work context is created in meetings and then lost because it is hard to capture consistently. This product is a **local-first** macOS desktop app that makes it trivial to:

1) capture meeting discussions/notes per project, and
2) convert those notes into actionable tickets (drafts) with traceable context, and
3) manage those tickets on a per-project Kanban board.

The **top priority** is preserving meeting discussions and outcomes. AI helps *expand notes into drafts*, but the app must be valuable even when the LLM is unavailable.

## 2) Goals
- **Never lose meeting outcomes**: fast capture, autosave, easy project assignment.
- **Single source of truth**: projects, notes, and tickets live in the app (export optional).
- **Fast ticket drafting**: one-click “Extract tickets” from notes with a lightweight review step.
- **Traceability**: every ticket links back to the exact note(s)/excerpt(s) that produced it.
- **Simple project context**: no indexing; optional per-project `PROJECT_CONTEXT.md` that the user maintains.

## 3) Non-goals (initially)
- Automatic audio recording, transcription, speaker diarization, or Teams integration.
- Heavy repository indexing, embeddings, or background code search.
- Multi-user collaboration, cloud sync, or team permissions.
- Full Jira parity. (Optional export/integration later.)

## 4) Target platform and constraints
- **Platform**: macOS **26** (latest major macOS release).
- **Form factor**: native macOS desktop app (Swift/SwiftUI recommended).
- **Local-first**: all notes/tickets stored locally; network used only for calls to the company internal LLM.
- **LLM**: company-internal “GPT-like” model via a provided library.
- **Project scale**: typically <10 active projects.
- **Project structure** (common case): `frontend/` (ReactJS) + `backend/` (Python), plus optional extra components.

## 5) Key concepts
- **Project**: a unit of work mapped to a local folder (repo) and a Kanban board.
- **Meeting Note** (or “Note”): text captured during/after a meeting, tied to a Project.
- **Ticket**: a unit of work on the Kanban board; may be manually created or extracted from notes.
- **Project context file**: `PROJECT_CONTEXT.md` (user-maintained) that can be optionally included when extracting tickets.

## 6) Primary user journey (happy path)
1) User selects a Project (or creates one) at meeting start.
2) User captures bullets in a Note (autosaved).
3) After the meeting, user clicks **Extract tickets**.
4) App generates a set of **draft tickets** (using the internal LLM), each with:
   - what/why,
   - acceptance criteria,
   - open questions/assumptions,
   - and **source excerpts** from the note.
5) User approves/edits/merges drafts.
6) Tickets appear in the Project’s **Backlog** column.
7) User drags tickets across the board; opens ticket details; uses **Copy Prompt** to send to external coding tools.

## 7) Functional requirements

### P0 (Must-have)

#### 7.1 Projects
- Create a Project by selecting a local folder (project root).
- Display all Projects with: name, path, last activity (latest note/ticket update), archived status.
- Archive/unarchive Projects (no deletion required in P0).
- Project settings:
  - configurable default Kanban columns (use a default set initially),
  - optional path to `PROJECT_CONTEXT.md` (default: `<projectRoot>/PROJECT_CONTEXT.md`).
- Robust handling if a project folder moves:
  - show “missing folder” state,
  - allow re-linking to a new location.

#### 7.2 Notes (meeting capture)
- Create Note for a Project with:
  - title (optional; defaults to timestamp),
  - body (plain text or Markdown; must support quick bullet capture),
  - meeting datetime (default to now),
  - optional attendees list (freeform),
  - optional tags.
- Autosave and preserve history (at least created/updated timestamps).
- Notes list per project with search by title/body.

#### 7.3 Tickets (Kanban)
- Default columns: **Backlog**, **Doing**, **Blocked**, **Done**.
- Drag-and-drop tickets between columns.
- Reorder tickets within a column.
- Ticket fields (minimum):
  - title
  - status (column)
  - what/why (problem + proposal)
  - acceptance criteria (checklist)
  - priority (e.g., P0–P3 or High/Med/Low)
  - tags (optional)
  - links to source notes/excerpts (traceability)

#### 7.4 Ticket extraction from notes (LLM)
- User chooses a Note and clicks **Extract tickets**.
- User can toggle:
  - include `PROJECT_CONTEXT.md` (if available),
  - desired granularity (few large tickets vs many small tickets).
- App submits a structured request to internal LLM and expects **strict JSON** output (see `docs/LLM_SPEC.md`).
- App shows results in a **Draft Review** UI where user can:
  - accept/reject individual drafts,
  - edit drafts,
  - merge duplicates,
  - add follow-up questions as separate tickets (optional).
- After confirmation, accepted drafts are created as Tickets in Backlog.
- Reliability requirements:
  - if LLM call fails, notes are still saved; job can be retried later.
  - if JSON is invalid, app offers a “retry” and a “view raw response” option.

#### 7.5 Prompt export (for external coding tools)
Tickets must have a **Copy Prompt** action that produces a high-signal prompt the user can paste into tools like Claude/Cursor/Codex/Copilot.

P0 approach (keep simple and reliable):
- Prompt is produced by **templating** from ticket fields + (optional) `PROJECT_CONTEXT.md`.
- Provide at least:
  - “Implementation prompt” (build steps + acceptance criteria)
  - “Clarifying questions prompt” (if the ticket has open questions)

#### 7.6 Data portability (basic)
- Export a project (notes + tickets) to a human-readable format (e.g., Markdown or JSON).
- Import is optional in P0; if skipped, ensure the on-disk store can be backed up with Time Machine.

### P1 (Should-have)
- “Quick note” capture UI optimized for meetings (minimal chrome, keyboard-first).
- Keyboard shortcuts for: new note, search, extract tickets, copy prompt.
- Attachments to notes/tickets (links, small files, screenshots).
- Note “finalize/lock” (optional) to preserve a meeting record.
- Board filters (tags, priority, status) and global search.
- Per-project prompt templates and defaults.

### P2 (Nice-to-have / later)
- Jira publishing (MCP or API), with user-mapped fields.
- “Context refresh assistant” that helps update `PROJECT_CONTEXT.md` via snapshot prompts.
- Deeper repo reading for a single ticket (user-approved, small file set).
- Multi-device sync (still local-first; sync as an optional layer).

## 8) Non-functional requirements
- **Local-first reliability**: note capture must never block on network calls.
- **Performance**: operations on <10 projects and thousands of tickets/notes should feel instantaneous.
- **Privacy**:
  - default to minimal logging,
  - only send data to internal LLM when user requests extraction,
  - allow excluding `PROJECT_CONTEXT.md` from requests.
- **Accessibility**: keyboard-first UX; VoiceOver-friendly controls; sufficient contrast.
- **Recoverability**: avoid data corruption; provide a simple backup/export path.

## 9) Success metrics (practical)
- Meeting capture: user creates a note in <15 seconds from app open.
- Adoption: % of meetings with a captured note increases over 2–4 weeks.
- Output: average number of accepted tickets per meeting note (user-defined “good”).
- Time saved: reduced “post-meeting recall time” and fewer missed tasks.

## 10) Out of scope (explicit)
- Automatic audio recording/transcription.
- Building code changes directly from the app (the app produces prompts, not code).
- Full code indexing/search for all repos.

## 11) Open questions
- Storage: do we store everything only in the app DB, or optionally mirror notes/tickets into the project folder?
- Note format: plain text vs Markdown vs rich text (Markdown recommended for portability).
- Ticket IDs: human-readable per-project numbering (e.g., PROJ-123) vs UUID only.
- Context file location: force `<projectRoot>/PROJECT_CONTEXT.md` or allow arbitrary path?
- LLM output: should we require a minimum “source excerpt” per ticket to enforce traceability?

## 12) Risks and mitigations
- **LLM hallucination** → enforce strict JSON, require “assumptions/questions”, and show sources.
- **User trust** → keep draft review mandatory; never auto-create tickets without review.
- **Sensitive data leakage** → make “include context file” opt-in; add redaction guidance; avoid verbose logging.

