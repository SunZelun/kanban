# Security & privacy (local-first)

## Data classification
Assume Notes may contain sensitive company information (roadmaps, incidents, customer details, internal systems).

## Local-first guarantees
- Notes/tickets are stored locally on the Mac.
- The app remains fully usable for capture and management without any network access.
- LLM calls occur only when the user explicitly triggers ticket extraction (or other future AI actions).

## What data is sent to the internal LLM
For ticket extraction:
- Always: the selected Note content (title/body/metadata).
- Optional (user-controlled): `PROJECT_CONTEXT.md`.

Never sent in P0:
- Full repo contents.
- Background-collected code/doc indexes.

## Storage and OS protections
- Store app DB and attachments under `~/Library/Application Support/<AppName>/`.
- Rely on macOS user account protections and FileVault (where enabled).
- Avoid storing secrets in plain text. Use Keychain for any tokens/credentials (if needed).

## Logging policy
- Default: do not log note bodies, context file contents, or raw LLM responses.
- Log only minimal metadata for debugging (timestamps, job status, error codes).
- Provide a user-visible “diagnostics” toggle if verbose logging is ever added.

## Permissions and file access
- The app needs read access to selected project folders only to:
  - display the path,
  - optionally read `PROJECT_CONTEXT.md`.
- Use security-scoped bookmarks for stable access if sandboxed.

## UX privacy requirements
- Clear UI indicator when content will be sent to the LLM (“This will send your note (and optionally context) to the internal model.”).
- Per-project default: include/exclude context file.

