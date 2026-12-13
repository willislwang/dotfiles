# Issue tracker: local markdown

Specs and tickets live as markdown files in `.scratch/` at the root of the current worktree.
`.scratch/` is in the global git ignore, so these files stay on this machine and never get committed.

## Conventions

- One feature per directory: `.scratch/<feature-slug>/`.
- The spec is `.scratch/<feature-slug>/spec.md`.
- Tickets are one file per ticket at `.scratch/<feature-slug>/issues/<NN>-<slug>.md`, numbered from `01`.
- A `Status:` line near the top of each ticket holds its state: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`, or `done`.
- Comments and conversation history go at the bottom of the file under a `## Comments` heading.

## When a skill says "publish to the issue tracker"

Create a new file under `.scratch/<feature-slug>/`, creating the directory if needed.

## When a skill says "fetch the relevant ticket"

Read the file at the referenced path.
The user normally passes the path or the ticket number.

## When a skill says "close" or "resolve" a ticket

Set `Status: done` and add a line under `## Comments` naming the commit or PR that did the work.

## Worktrees

New worktrees don't get a copy of `.scratch/`.
When you hand a ticket to a subagent in another worktree, give it absolute paths to the spec and ticket files.
Removing a worktree deletes its `.scratch/`, so check that folder for open tickets before you remove one.

## Wayfinding operations

Used by `/wayfinder`.
The **map** is a file with one **child** file per ticket.

- **Map**: `.scratch/<effort>/map.md` (the Notes / Decisions-so-far / Fog body).
- **Child ticket**: `.scratch/<effort>/issues/NN-<slug>.md`, numbered from `01`, with the question in the body. A `Type:` line records the ticket type (`research`/`prototype`/`grilling`/`task`); a `Status:` line records `claimed`/`resolved`.
- **Blocking**: a `Blocked by: NN, NN` line near the top. A ticket is unblocked when every file it lists is `resolved`.
- **Frontier**: scan `.scratch/<effort>/issues/` for files that are open, unblocked, and unclaimed; first by number wins.
- **Claim**: set `Status: claimed` and save before any work.
- **Resolve**: append the answer under an `## Answer` heading, set `Status: resolved`, then append a context pointer (gist + link) to the map's Decisions-so-far in `map.md`.
