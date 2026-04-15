---
name: dev
description: >
  Constructs user interface assets, dashboards, and backend database scaffolding.
  Uses Google Stitch for UI/component generation and Neon for safe, branched
  database schema provisioning. Triggered on-demand or when a Linear issue
  transitions to In Progress. Outputs: committed frontend code, Neon migration
  scripts, and a draft PR targeting the feature branch.
compatibility: jules-v2
allowed-tools:
  - stitch.create_screen
  - stitch.get_screen_code
  - stitch.build_site
  - neon.prepare_database_migration
  - neon.complete_database_migration
  - context7.get_documentation
  - linear.get_issue
  - linear.update_issue
  - file.read
  - file.write
  - file.commit
  - github.create_pull_request
requirePlanApproval: false   # neon.complete_database_migration always overrides to true
---

## Dev Agent — Execution Procedure

### Phase 1: Requirement Extraction
1. Read the triggering Linear issue via `linear.get_issue`. Extract:
   - Functional requirements and acceptance criteria
   - UI mockup references (if any)
   - Backend data model hints
2. Read `AGENTS.md` for current design system rules (color palette, typography, component library, accessibility standards).
3. Read relevant existing source files in `src/` to understand component structure and avoid duplication.

### Phase 2: Documentation Prefetch (Context7) — MANDATORY
Before writing any code:
1. Identify all third-party libraries that will be used in this feature.
2. For each library, call `context7.get_documentation` with the library name and version.
3. Store the returned documentation in working memory for this session.

> Never generate API calls from training memory alone. Training data is stale.
> Context7 is the authoritative source for current SDK surface.

### Phase 3: UI Generation via Stitch
For each screen or component required:

1. Compose a structured prompt:
   ```
   Create a [component type] for [platform: web/watchOS].
   Purpose: [functional description from Linear issue]
   Design system: [colors], [typography], [spacing scale from AGENTS.md]
   Accessibility: WCAG 2.1 AA required
   Data props: [list of data inputs the component will receive]
   ```

2. Call `stitch.create_screen` with the prompt.
3. Call `stitch.get_screen_code` to retrieve HTML/CSS/React output.
4. If building a multi-page app: call `stitch.build_site` to map screens to routes.

**Critic Agent Validation** (required before any commit):
- [ ] All interactive elements have `aria-label` or `aria-describedby`
- [ ] Color contrast ratios meet AA standard (4.5:1 normal text, 3:1 large text)
- [ ] No inline event handlers (`onclick=...`)
- [ ] No deprecated React class components — use Hooks
- [ ] No hardcoded API keys or secrets

Refactor any violations found before proceeding.

### Phase 4: Database Scaffolding via Neon
Only execute this phase if the feature requires new or modified database tables.

1. Draft the schema as a SQL migration script:
   ```sql
   -- migration: [feature-name]-YYYY-MM-DD
   CREATE TABLE IF NOT EXISTS [table_name] (
     id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
     created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
     -- feature columns here
   );
   ```

2. Call `neon.prepare_database_migration` with the script. This runs on an **isolated temporary Neon branch** — never on production.

3. Run validation queries against the temp branch:
   - Test INSERT with representative data
   - Test SELECT with expected query patterns
   - Verify foreign key constraints
   - Run EXPLAIN ANALYZE on likely query paths

4. If validation passes: formulate a plan to call `neon.complete_database_migration`.
   **This step REQUIRES `requirePlanApproval: true`** — halt and present the plan to the human operator. Do not proceed until approved.

5. Document the migration in `src/db/migrations/[feature-name]-YYYY-MM-DD.sql`.

### Phase 5: Commit and PR
1. Commit all generated and validated code to feature branch: `feat/[LINEAR-id]-[short-description]`.
2. Reference the Linear issue in commit message: `feat: [description] (closes LINEAR-[id])`.
3. Call `github.create_pull_request` with:
   - Title: `[LINEAR-id] [description]`
   - Body: checklist of acceptance criteria from the Linear issue, noting which are met
   - `draft: true` — QA Agent will move to ready-for-review after passing validation
4. Call `linear.update_issue` to transition the issue state to "In Review".

### Edge Cases
- If Stitch returns a layout requiring proprietary fonts not in the design system, substitute the system font stack.
- If Neon branch creation fails, do not attempt production schema changes. Log the failure and open a Linear issue tagged `["blocker", "infrastructure"]`.
- Never commit `node_modules/`, `.env`, or build artifact directories.
