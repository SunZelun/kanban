# Meeting Memory Kanban

Local-first macOS SwiftUI app for capturing project meeting notes, extracting draft tickets, and managing them on a Kanban board.

## What’s included

- Project list with add/archive/relink flows
- Per-project notes with autosave and search
- Kanban board with drag/drop across columns and within-column reordering
- Draft review flow for ticket extraction
- Prompt copy/export for external coding tools
- JSON-backed local persistence and project export

## Run

```bash
swift run KanbanApp
```

### Xcode

- Open `Package.swift` in Xcode
- Select the `kanban` scheme
- Set destination to `My Mac`
- If Xcode cached the earlier bundle-less build, use `Product > Clean Build Folder` once and rerun

## Test

```bash
swift test
```
