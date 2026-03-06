# LLM spec — Ticket extraction (internal model)

## Goals
- Convert a single Note into a set of draft Tickets.
- Preserve meeting outcomes by requiring each ticket to cite the note via “source excerpts”.
- Avoid hallucinations by forcing the model to list unknowns as questions/assumptions.

## Non-goals
- Perfect technical accuracy of implementation steps.
- Full repo understanding or indexing.
- Auto-creating tickets without user review.

## Inputs
The app composes a request from:
- Note:
  - title
  - meetingAt
  - attendees (optional)
  - body text (primary input)
- Optional `PROJECT_CONTEXT.md` content (user-maintained; opt-in toggle)
- User options:
  - granularity: `coarse | medium | fine`
  - maxTickets (optional; default e.g. 10–20)

## Output requirements
- Output must be **valid JSON** only (no prose).
- Must conform to the schema below.
- Each ticket must include at least one `sourceExcerpts[]` entry extracted from the note body (short and verbatim).
- If the note is too vague, return fewer tickets and add `questions[]`.

## JSON schema (draft)
The app can embed this as an internal schema for validation.

```json
{
  "type": "object",
  "required": ["tickets"],
  "properties": {
    "tickets": {
      "type": "array",
      "items": {
        "type": "object",
        "required": [
          "title",
          "problem",
          "proposal",
          "acceptanceCriteria",
          "priority",
          "questions",
          "assumptions",
          "sourceExcerpts"
        ],
        "properties": {
          "title": { "type": "string", "minLength": 3 },
          "problem": { "type": "string" },
          "proposal": { "type": "string" },
          "acceptanceCriteria": {
            "type": "array",
            "items": { "type": "string" }
          },
          "priority": { "type": "string", "enum": ["P0", "P1", "P2", "P3"] },
          "effort": { "type": "string", "enum": ["S", "M", "L"], "nullable": true },
          "tags": { "type": "array", "items": { "type": "string" } },
          "questions": { "type": "array", "items": { "type": "string" } },
          "assumptions": { "type": "array", "items": { "type": "string" } },
          "sourceExcerpts": {
            "type": "array",
            "minItems": 1,
            "items": { "type": "string" }
          }
        }
      }
    }
  }
}
```

## Prompt template (ticket extraction)
Use a system/developer prompt that enforces strict JSON.

Recommended structure:
- Role: “You convert meeting notes into actionable software tickets.”
- Constraints:
  - “Return JSON only.”
  - “Do not invent missing details; add questions and assumptions instead.”
  - “Each ticket must include at least one verbatim excerpt from the note.”
- Guidance:
  - Prefer work items that are implementable in 1–3 days (unless user requested coarse granularity).
  - If frontend/backend are both relevant, mention both in proposal/acceptance criteria.

Example (conceptual; adapt to internal library):
```text
You are an assistant that turns meeting notes into draft tickets for a single project.

Return ONLY valid JSON matching the provided schema.
Do not include any other text.

INPUT NOTE:
Title: {{noteTitle}}
Meeting time: {{meetingAt}}
Attendees: {{attendees}}
Body:
{{noteBody}}

OPTIONAL PROJECT CONTEXT (may be empty):
{{projectContext}}

USER PREFERENCES:
Granularity: {{granularity}}

REQUIREMENTS:
- Each ticket must include at least one short verbatim excerpt from the note body in sourceExcerpts.
- If details are missing, add questions[] and assumptions[] rather than guessing.
- acceptanceCriteria must be testable and specific where possible.
```

## Validation and recovery
- Validate JSON against schema.
- If invalid:
  - retry once with a “repair” instruction (“You returned invalid JSON; re-output valid JSON only…”)
  - otherwise show raw response and allow manual ticket creation.

## Privacy and data handling
- Only include `PROJECT_CONTEXT.md` when user opt-in is true.
- Avoid sending entire repo contents; in P0, no indexing or file crawling.

