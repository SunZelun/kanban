import Foundation

struct ExtractionOptions {
    let granularity: Granularity
    let maxTickets: Int
}

private struct DraftPayload: Encodable {
    let tickets: [DraftTicket]
}

protocol TicketExtractionEngine: Sendable {
    func extract(
        note: Note,
        project: Project,
        projectContext: String?,
        options: ExtractionOptions
    ) async throws -> ExtractionDraft
}

struct OfflineTicketExtractionEngine: TicketExtractionEngine, Sendable {
    func extract(
        note: Note,
        project: Project,
        projectContext: String?,
        options: ExtractionOptions
    ) async throws -> ExtractionDraft {
        let slices = Array(chunkedSegments(from: note.body, granularity: options.granularity).prefix(options.maxTickets))

        let drafts = slices.enumerated().map { index, slice in
            makeDraft(from: slice, note: note, projectContext: projectContext, fallbackIndex: index + 1)
        }

        let payload = DraftPayload(tickets: drafts).encodedJSONString()

        return ExtractionDraft(
            id: UUID(),
            projectId: project.id,
            noteId: note.id,
            includeContext: projectContext?.isEmpty == false,
            granularity: options.granularity,
            drafts: drafts,
            rawResponse: payload,
            createdAt: Date()
        )
    }

    private func chunkedSegments(from body: String, granularity: Granularity) -> [String] {
        let paragraphs = body
            .split(separator: "\n\n")
            .flatMap { paragraph -> [String] in
                let trimmedParagraph = String(paragraph).trimmed()
                if trimmedParagraph.isEmpty {
                    return []
                }

                let lines = trimmedParagraph
                    .split(whereSeparator: \.isNewline)
                    .map { String($0).trimmed() }
                    .filter { $0.isEmpty == false }

                let bulletLines = lines.filter { $0.hasBulletPrefix }
                if bulletLines.isEmpty == false {
                    return bulletLines.map { $0.removingBulletPrefix().trimmed() }
                }

                return [trimmedParagraph]
            }

        let cleaned = paragraphs.filter { $0.isEmpty == false }
        guard cleaned.isEmpty == false else {
            return ["Follow up on meeting outcomes captured in this note."]
        }

        switch granularity {
        case .fine:
            return cleaned
        case .medium:
            return mergeShortSegments(cleaned, threshold: 55)
        case .coarse:
            return cleaned.chunked(into: 2).map { $0.joined(separator: "\n") }
        }
    }

    private func mergeShortSegments(_ segments: [String], threshold: Int) -> [String] {
        var merged: [String] = []
        var buffer: [String] = []

        func flushBuffer() {
            if buffer.isEmpty == false {
                merged.append(buffer.joined(separator: "\n"))
                buffer.removeAll()
            }
        }

        for segment in segments {
            if segment.count < threshold {
                buffer.append(segment)
                if buffer.joined(separator: "\n").count >= threshold {
                    flushBuffer()
                }
            } else {
                flushBuffer()
                merged.append(segment)
            }
        }

        flushBuffer()
        return merged
    }

    private func makeDraft(from segment: String, note: Note, projectContext: String?, fallbackIndex: Int) -> DraftTicket {
        let excerpt = segment.trimmed().prefix(220).description
        let title = segment.titleCandidate(fallbackIndex: fallbackIndex)
        let normalizedLowercased = segment.lowercased()

        let tags = inferredTags(from: normalizedLowercased)
        let questions = extractedQuestions(from: segment)
        let assumptions = buildAssumptions(from: segment, hasContext: projectContext?.isEmpty == false)
        let acceptanceCriteria = buildAcceptanceCriteria(from: segment, tags: tags, hasQuestions: questions.isEmpty == false)

        return DraftTicket(
            id: UUID(),
            reviewStatus: .unreviewed,
            title: title,
            problem: "Meeting notes indicate a follow-up is needed: \(excerpt)",
            proposal: "Turn this meeting outcome into an actionable change: \(segment.trimmed())",
            acceptanceCriteria: acceptanceCriteria,
            priority: inferredPriority(from: normalizedLowercased),
            effort: inferredEffort(from: normalizedLowercased),
            tags: tags,
            questions: questions,
            assumptions: assumptions,
            sourceExcerpts: [excerpt]
        )
    }

    private func inferredPriority(from segment: String) -> TicketPriority {
        if segment.contains(anyOf: ["urgent", "blocker", "incident", "today", "asap"]) {
            .p0
        } else if segment.contains(anyOf: ["important", "this week", "critical", "must"]) {
            .p1
        } else if segment.contains(anyOf: ["cleanup", "refactor", "follow up", "later"]) {
            .p2
        } else {
            .p3
        }
    }

    private func inferredEffort(from segment: String) -> String {
        if segment.contains(anyOf: ["spike", "investigate", "align"]) {
            "S"
        } else if segment.contains(anyOf: ["integrate", "workflow", "screen", "api"]) {
            "M"
        } else if segment.count > 180 {
            "L"
        } else {
            "M"
        }
    }

    private func inferredTags(from segment: String) -> [String] {
        var tags: [String] = []

        let candidates: [(String, [String])] = [
            ("frontend", ["frontend", "ui", "screen", "react"]),
            ("backend", ["backend", "api", "service", "python"]),
            ("data", ["data", "storage", "database", "persist"]),
            ("bug", ["bug", "broken", "issue", "fix"]),
            ("testing", ["test", "qa", "validate"]),
            ("infra", ["deploy", "infra", "pipeline", "ops"]),
        ]

        for (tag, keywords) in candidates where segment.contains(anyOf: keywords) {
            tags.append(tag)
        }

        return tags
    }

    private func extractedQuestions(from segment: String) -> [String] {
        let sentences = segment
            .split(whereSeparator: { ".!?".contains($0) })
            .map { String($0).trimmed() }
            .filter { $0.isEmpty == false }

        let questionLike = sentences.filter {
            $0.contains("?") || $0.lowercased().contains(anyOf: ["confirm", "clarify", "decide", "unknown", "tbd"])
        }

        if questionLike.isEmpty {
            return ["What details still need confirmation before implementation starts?"]
        }

        return Array(questionLike.prefix(3))
    }

    private func buildAssumptions(from segment: String, hasContext: Bool) -> [String] {
        var assumptions = ["Assumes the note captures the latest agreed direction."]

        if hasContext {
            assumptions.append("Assumes the optional project context is current and safe to follow.")
        } else {
            assumptions.append("Assumes repo-specific details will be confirmed before implementation.")
        }

        if segment.lowercased().contains(anyOf: ["frontend", "backend"]) {
            assumptions.append("Assumes changes may span multiple project layers.")
        }

        return assumptions
    }

    private func buildAcceptanceCriteria(from segment: String, tags: [String], hasQuestions: Bool) -> [String] {
        var criteria = [
            "The agreed change from the note is captured in an implementable ticket.",
            "The final solution covers this meeting outcome: \(segment.trimmed()).",
        ]

        if tags.contains("frontend") {
            criteria.append("Any UI impact is reflected in the relevant screens and interactions.")
        }

        if tags.contains("backend") {
            criteria.append("Any service or API impact is documented and implemented.")
        }

        if hasQuestions {
            criteria.append("Open questions are answered or explicitly tracked before completion.")
        }

        return criteria
    }
}
