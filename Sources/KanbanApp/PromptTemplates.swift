import Foundation

extension PromptTemplate {
    static var defaults: [PromptTemplate] {
        let now = Date()

        return [
            PromptTemplate(
                id: UUID(),
                kind: .implementation,
                name: PromptTemplateKind.implementation.title,
                template: """
                You are planning work for project {{project_name}}.

                Ticket: {{ticket_title}}
                Priority: {{ticket_priority}}
                Tags: {{ticket_tags}}

                Why this matters:
                {{ticket_problem}}

                Proposed change:
                {{ticket_proposal}}

                Acceptance criteria:
                {{ticket_acceptance_criteria}}

                Open questions:
                {{ticket_questions}}

                Assumptions:
                {{ticket_assumptions}}

                Source excerpts:
                {{ticket_sources}}

                Project context:
                {{project_context}}

                Produce:
                1. An implementation plan
                2. Likely files or components affected
                3. Validation steps that prove each acceptance criterion
                """,
                createdAt: now,
                updatedAt: now
            ),
            PromptTemplate(
                id: UUID(),
                kind: .clarifyingQuestions,
                name: PromptTemplateKind.clarifyingQuestions.title,
                template: """
                You are helping clarify an engineering ticket for project {{project_name}}.

                Ticket: {{ticket_title}}
                Why:
                {{ticket_problem}}

                Proposed change:
                {{ticket_proposal}}

                Acceptance criteria:
                {{ticket_acceptance_criteria}}

                Existing open questions:
                {{ticket_questions}}

                Assumptions to validate:
                {{ticket_assumptions}}

                Relevant source excerpts:
                {{ticket_sources}}

                Project context:
                {{project_context}}

                Produce the most important clarifying questions first, grouped by product, technical, and rollout risk.
                """,
                createdAt: now,
                updatedAt: now
            ),
        ]
    }
}

enum PromptRenderer {
    static func render(
        template: PromptTemplate,
        project: Project,
        ticket: Ticket,
        sources: [TicketSource],
        projectContext: String?
    ) -> String {
        let replacements: [String: String] = [
            "{{project_name}}": project.name,
            "{{project_root}}": project.rootPathDisplay,
            "{{ticket_title}}": ticket.title.ifEmpty("Untitled Ticket"),
            "{{ticket_priority}}": ticket.priority.rawValue,
            "{{ticket_tags}}": ticket.tags.joinedList(),
            "{{ticket_problem}}": ticket.problem.ifEmpty("None provided."),
            "{{ticket_proposal}}": ticket.proposal.ifEmpty("None provided."),
            "{{ticket_acceptance_criteria}}": ticket.acceptanceCriteria.bulletedList(),
            "{{ticket_questions}}": ticket.questions.bulletedList(defaultText: "None."),
            "{{ticket_assumptions}}": ticket.assumptions.bulletedList(defaultText: "None."),
            "{{ticket_sources}}": sources.map(\.excerpt).bulletedList(defaultText: "No linked note excerpts."),
            "{{project_context}}": projectContext?.trimmed().ifEmpty("No project context included.") ?? "No project context included.",
        ]

        return replacements.reduce(template.template) { partialResult, pair in
            partialResult.replacingOccurrences(of: pair.key, with: pair.value)
        }
    }
}
