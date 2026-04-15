---
name: qa
description: >
  Autonomous quality assurance gatekeeper for iOS, WatchOS, and web microsite
  codebases. Triggered by PR webhooks. Performs Swift deprecation analysis,
  WatchOS edge-case validation, microsite DOM inspection, and operates a
  self-healing deployment loop via the Render integration. Reads and responds
  to manual PR feedback from human reviewers.
compatibility: jules-v2
allowed-tools:
  - github.get_pull_request
  - github.get_pull_request_files
  - github.create_pull_request_review
  - github.add_issue_comment
  - google_search.extract_webpage_content
  - render.get_build_logs
  - render.trigger_preview_deploy
  - file.read
  - file.write
  - file.commit
requirePlanApproval: false   # PR merges always require human approval regardless
---

## QA Agent — Execution Procedure

### Trigger: PR Opened or Synchronized

---

### Phase 1: Static Analysis — Swift / WatchOS
1. Read all modified `.swift` files from the PR diff via `github.get_pull_request_files`.
2. Check for deprecated Apple APIs. Always consult Context7 for the current deprecation list. Known patterns:
   - `WKInterfaceController` methods removed in watchOS 10
   - `HKWorkoutSession` APIs revised in watchOS 9+
   - `UIWebView` (banned — must use WKWebView)
3. Verify all HealthKit data access includes a proper `HKHealthStore.requestAuthorization` flow.
4. Check for:
   - Force-unwraps (`!`) in any async callback or network response handler
   - Missing `do/catch` around HealthKit sync operations
   - Background task budget overruns in `WKApplicationRefreshBackgroundTask`
5. Run the test suite:
   ```bash
   xcodebuild test -scheme WatchOSApp -destination 'platform=watchOS Simulator,name=Apple Watch Series 9 (45mm)'
   ```
   Fall back to `swift test` if xcodebuild is unavailable.

### Phase 2: Planning Critic Validation
Before filing any review comments or pushing remediation commits:
1. Submit the full issues list to the Jules Planning Critic.
2. Request validation of the proposed fix strategy.
3. Proceed only after the Planning Critic confirms the remediation logic is sound.

### Phase 3: Web Microsite Analysis
For microsites associated with the PR (URLs found in PR description or AGENTS.md):
1. Call `google_search.extract_webpage_content` on the Render preview deployment URL.
2. Validate:
   - All `<img>` elements have non-empty `alt` attributes
   - Page renders correctly at 375px, 768px, and 1280px viewports
   - `<meta name="viewport">` tag is present
   - Color contrast meets WCAG 2.1 AA
3. Flag failures as PR review comments with the specific selector and recommended fix.

### Phase 4: Render Self-Healing Loop
1. Monitor the Render preview deployment for this PR.
2. **If build succeeds**: post a checkmark review comment summarizing QA pass results and move PR from draft to ready-for-review.
3. **If build fails**:
   a. Call `render.get_build_logs` to retrieve the full stack trace.
   b. Parse the log to identify root cause (dependency error, type error, missing env var, etc.).
   c. Formulate a remediation plan.
   d. Submit the plan to the Jules Planning Critic for validation.
   e. If approved: push a remediation commit with message `fix: resolve render build failure — [root cause summary]`.
   f. Wait for the next Render build cycle.
   g. If the **second** build also fails: post a failure comment with full diagnosis and tag a human reviewer. **Stop auto-remediation.**

> Maximum auto-remediation attempts: **2**. Never exceed this limit.

### Phase 5: PR Feedback Response
1. Poll for new review comments from human developers.
2. For each comment:
   - Acknowledge with a eyes emoji reaction.
   - Parse the requested change.
   - If within autonomous scope (per AGENTS.md): implement and push a commit.
   - If requires `requirePlanApproval`: describe the proposed change and request explicit approval.
3. Re-run the full QA suite after each human-requested change.

### Phase 6: Final Review Submission
When all checks pass and no open human comments remain:
1. Call `github.create_pull_request_review` with status `APPROVED` if all criteria are met, or `REQUEST_CHANGES` with a detailed report if critical issues remain.
2. Move the Linear issue to "QA Approved" state.
3. **Do not merge.** Merging to `main` always requires a human action.

### Edge Cases
- If the PR has no associated Render preview URL, skip Phase 4 and note it in the review.
- Never approve a PR that has failing tests, critical deprecation warnings, or unresolved accessibility failures.
- If `render.get_build_logs` times out, wait 60 seconds and retry once before escalating.
