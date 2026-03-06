# Project context workflow (no indexing)

## Overview
Each project may optionally provide a single user-maintained context file:
- `PROJECT_CONTEXT.md`

The app can attach this context file to LLM requests (opt-in) to improve ticket drafting. The app does **not** index or crawl the repository in P0.

## Recommended repo layout (common case)
- `frontend/` — ReactJS app
- `backend/` — Python service
- Optional additional component folders (workers, infra, scripts, etc.)

## One-time setup per project
1) Generate a snapshot file locally (example script; run from project root):

```sh
(
  echo "# Project Snapshot"; date; echo; pwd; echo
  git status -sb 2>/dev/null || true
  git log -1 --oneline 2>/dev/null || true
  echo; echo "## Folders (depth 3)"; find . -maxdepth 3 -type d -not -path '*/.git*' | sed 's|^\\./||' | sort
  echo; for f in README.md frontend/package.json backend/pyproject.toml backend/requirements.txt; do
    [ -f "$f" ] && { echo; echo "## $f"; sed -n '1,200p' "$f"; }
  done
) > PROJECT_SNAPSHOT.md
```

2) Paste `PROJECT_SNAPSHOT.md` into the internal LLM with this prompt, and save the output to `PROJECT_CONTEXT.md` in the repo root.

```text
You are generating PROJECT_CONTEXT.md for a local-first macOS app that turns meeting notes into project tickets.
Goal: be concise, stable headings, and useful for ticket generation (not a full spec). No secrets.

INPUTS:
- PROJECT_SNAPSHOT.md (repo tree + key files)
- (Optional) existing PROJECT_CONTEXT.md to update in-place

OUTPUT:
- Return ONLY the full contents of PROJECT_CONTEXT.md (Markdown).
- Keep it <= ~2 pages if possible.

REQUIRED SECTIONS:
1) Project Summary
2) Repo Layout
3) How to Run (frontend + backend)
4) How to Test (frontend + backend)
5) Key Components + Responsibilities
6) Integration Points
7) Conventions / Constraints
8) Current Risks / Known Issues
9) Glossary

RULES:
- If something is unknown, write “Unknown” + what to check next.
- Do not include credentials, tokens, or private URLs; redact if found.
```

## Updating `PROJECT_CONTEXT.md`
Lightweight options:
- **Manual edits** when a major change happens.
- **Regenerate** from a fresh `PROJECT_SNAPSHOT.md` periodically (e.g., weekly) or when the repo changes significantly.

## How the app uses `PROJECT_CONTEXT.md`
- Default behavior: extraction works with **note only**.
- Optional: include `PROJECT_CONTEXT.md` to help produce more accurate ticket drafts.
- The user should be able to exclude context by default for sensitive projects.

