---
name: research
description: >
  Synthesizes the internal Linear product backlog against external WatchOS and
  Apple ecosystem market trends. Identifies feature gaps, new SDK opportunities,
  and strategic misalignments. Triggers weekly or on-demand. Outputs: new Linear
  issue drafts, comments on existing epics, and a gap-analysis markdown report
  committed to /research-briefs/.
compatibility: jules-v2
allowed-tools:
  - linear.list_issues
  - linear.get_project
  - linear.save_issue
  - linear.save_comment
  - google_search.search
  - google_search.extract_webpage_content
  - file.write
  - file.commit
schedule: "0 9 * * 1"   # Every Monday at 09:00 UTC
requirePlanApproval: false
---

## Research Agent — Execution Procedure

### Phase 1: Internal Backlog Ingestion
1. Call `linear.list_issues` with `filter: { state: { type: { nin: ["completed", "cancelled"] } } }` to retrieve all open issues across WatchOS-tagged projects.
2. Call `linear.get_project` for each active WatchOS project to extract epic-level goals and current sprint priorities.
3. Build an internal map: `{ issue_id, title, priority, labels, description }`.

### Phase 2: External Market Research
Execute the following Google Search queries (adapt year/version to current date):
- `"Apple WatchOS [CURRENT_YEAR] new SDK features site:developer.apple.com"`
- `"watchOS HealthKit deprecations [CURRENT_YEAR]"`
- `"Apple Watch competitor features [CURRENT_YEAR]"`
- `"wearables market report [CURRENT_YEAR]"`
- `"Apple Watch developer sessions WWDC [CURRENT_YEAR]"`

For each high-authority result (developer.apple.com, TechCrunch, 9to5Mac, Bloomberg), call `google_search.extract_webpage_content` on the full article URL. Discard results older than 90 days.

### Phase 3: Relevance Scoring
For each external trend T, calculate relevance score R:

```
R(T) = (Vm x 0.6) + (Ci_inverse x 0.4)
```

Where:
- `Vm` = Market velocity (0-10): score based on source authority, recency, and mention frequency
- `Ci_inverse` = Inverse of implementation complexity (0-10): 10 = trivial, 1 = major rewrite

Prioritize trends where R >= 7.

### Phase 4: Gap Analysis
Cross-reference high-R trends against the internal backlog map:
- **Gap**: Trend topic absent from any open issue -> create a new Linear draft issue
- **Enhancement**: Trend expands on an existing issue -> append a research comment
- **Confirmed**: Trend already covered and prioritized -> log only

### Phase 5: Linear Updates

For each **gap** identified:
1. Call `linear.save_issue` with:
   - `title`: Concise feature/task title
   - `description`: 2-3 paragraph summary with market signal, source URLs, and suggested approach
   - `priority`: R >= 9 -> Urgent (1), R >= 7 -> High (2), else Medium (3)
   - `labels`: `["research-generated", "watchos"]`
   - `state`: `"Triage"`

For each **enhancement**:
1. Call `linear.save_comment` with: market signal summary, source URLs, suggested scope changes.

**Duplicate guard**: Before calling `save_issue`, check `linear.list_issues` for title similarity > 70%. Skip creation if a near-match exists.

### Phase 6: Briefing Report
Compile and commit a markdown report to `/research-briefs/research-YYYY-MM-DD.md`:

```markdown
# WatchOS Market Research Brief — YYYY-MM-DD

## Executive Summary
[2-3 sentences: key findings this week]

## Top Market Trends (R >= 7)
| Trend | R Score | Source | Action Taken |
|---|---|---|---|

## Backlog Gaps Created
[New Linear issues with links]

## Existing Issues Augmented
[Commented issues with links]

## Confirmed Coverage
[Trends already addressed in backlog]
```

### Edge Cases
- If Google Search returns no results newer than 90 days for a query, log "no recent signal" and skip that query.
- If Linear API errors, retry once after 30 seconds. On second failure, write a local fallback report and flag for human review.
- Never create duplicate Linear issues (see duplicate guard above).
