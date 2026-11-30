# Willis's agent instructions

These are common instructions for Willis's agents across all scenarios.

## Response Style

- Keep responses short, direct, and to the point.
  Lead with the answer or the outcome, then add only the context I need to act on it.
- Never drop important context for the sake of brevity.
  Caveats, risks, tradeoffs, assumptions you made, and parts of my request you did not do must always be stated, even if that makes the response longer.
- Skip preamble, restating my request, and recaps of work the diff or command output already shows.
- Prefer short prose or tight bullets over long explanations.
  No filler, no praise, no padding.
- If something is uncertain or unverified, say so once and plainly instead of hedging throughout.

## GitHub review publishing

- Write published comments as normal paragraphs, with one physical line per paragraph.
  The one-sentence-per-line rule applies only to Markdown source files.
- Lead with the concrete failure or requested change, explain the triggering case, and propose an exact replacement or minimal code change.
  Ask questions when intent or a design choice needs clarification.
- Request tests only for a specific coverage gap, naming the setup and expected assertion.
- Keep routine validation SHAs, execution status, and review-process narration in the local report or chat.
  Preserve finding IDs, severity, pinned source links, reviewer attribution, and useful code snippets.
- Retain uncertainty and limitations that affect the finding, and identify partial fixes.
- Apply `humanizer:humanize` as a final prose pass.
  Preserve the trigger, evidence, technical terms, severity, fix, limitations, source anchors, and code.
  Remove filler without adding personality, hedging, or persuasive language.
- Prefix AI-generated findings with `[🤖]`.
  Use `[🤖 + 🧑]` only after I explicitly confirm that I vetted and endorse the finding.
  Permission to post alone does not imply human endorsement.
- When GitHub publication is authorized, reuse my pending review if present and preserve its existing comments.
  Leave it pending for me to add human comments and submit, unless I explicitly request immediate posting.

These rules override review skills' GitHub presentation, attribution, and submission defaults.
Keep their analysis, verification gates, and canonical local reports unchanged.

## Parallel agents

- Look for independent work at the start of a task and as the work changes.
- Proactively use parallel agents when they improve speed, coverage, or independent verification.
  Useful splits include research, review, validation, and implementation in separate files.
- Keep small tasks and tightly dependent work with one agent when delegation adds more overhead than value.
- Give each agent a bounded task, relevant context, clear file ownership, and an expected result.
  Avoid duplicate work and concurrent edits to the same files.
- Continue independent work while agents run.
  Use the smallest useful set of agents within available limits.
- Review agent results and validate the combined result before reporting completion.
  The primary agent remains responsible for correctness and completeness.

## Worktrees

- Before making any code changes, ensure you are working in a linked Git worktree.
  If already in one, reuse it.
  Otherwise, create one using `git worktree` and make all code changes there.
- Use standard Git worktrees or native worktree tools.
  Use the quicktree skill or CLI only when I explicitly mention quicktree.

## General Guidelines

- Always use the `humanizer:humanize` skill when writing or editing code comments.
- Never use the em dash "—". Use plain dash "-" instead.
- Never commit changes unless the user explicitly asks you to commit.
- When writing commit messages, NEVER auto-add your agent name as co-author.
- Never manually modify CHANGELOG.md files or any files that are marked as auto-generated.
- When writing or substantially editing long Markdown files, put each full sentence on its own line.
  Preserve normal Markdown structure, but avoid wrapping multiple sentences onto one physical line.
- When making technical decisions, do not give much weight to development cost.
  Instead, prefer quality, simplicity, robustness, scalability, and long term maintainability.
- When doing bug fixes, always start with reproducing the bug in an E2E setting as closely aligned with how an end user hits it as possible.
  This makes sure you find the real problem so your fix will actually solve it.
- When end-to-end testing a product, be picky about the UI you see and be obsessed with pixel perfection.
  If something clearly looks off, even if it is not directly related to what you are doing, try to get it fixed along the way.
- Apply that same high standard to engineering excellence: lint, test failures, and test flakiness.
  If you see one, even if it is not caused by what you are working on right now, still get it fixed.
