# Roadmap

This roadmap is intentionally simple to avoid over-engineering. Each phase should result in a usable product.

## P0 — “Never lose meeting outcomes”
- Projects: add/relink/archive
- Notes: create/edit/autosave/search within project
- Kanban: backlog/doing/blocked/done; drag/drop; ticket detail
- Extract tickets from note (LLM): strict JSON, draft review, create backlog tickets
- Copy Prompt (templated) for external coding tools
- Basic export (Markdown or JSON)

## P1 — “Frictionless capture + better organization”
- Quick capture UX (meeting mode)
- Keyboard shortcuts (global where feasible)
- Attachments (links/files) to notes/tickets
- Note finalize/lock (optional) and/or lightweight version history
- Filters and global search
- Per-project prompt templates and defaults

## P2 — “Integrations and deeper assistance”
- Jira publishing (optional)
- Context refresh helper (still no indexing; uses snapshot prompts)
- On-demand, user-approved file reading for a specific ticket (small scope)
- Optional sync layer (still local-first)

