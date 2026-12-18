---
name: next-deal-test-cases
description: Write or update the manual test cases in a next-deal feature's specs/features/NN-*/test-cases.yml (synced to BrowserStack Test Management) for a feature, a task or a PR. Reads the spec's acceptance criteria, the design and the diff, covers every UI-facing AC plus roles and org scoping, empty/error/loading states, widths and keyboard/a11y, uses the next free id (never reuses one), and validates with the BrowserStack dry run. Edits only test-cases.yml. Use when asked to "write test cases for F02", "update test cases for F02 T3", "what should Vu test in PR 12", or "/next-deal-test-cases F02".
argument-hint: "<F02 | F02 T3 | #<PR> | branch> (default: the current branch)"
---

# Manual test cases (test-cases.yml)

Writes the cases a person (or `/next-deal-browser-test`) runs by hand in the
real app. Every case says where to go, what to do and what to see, so anyone
can run it without reading code.

Keep it **simple**: each case checks one behaviour that matters. A task
usually needs 3–10 new or changed cases; a whole feature more. Merge or drop
low-value ones.

## Ground rules

- **Edit only `specs/features/<NN>-*/test-cases.yml`**, in the task's
  worktree and branch (see Step 5). No code, no other spec files.
- **Don't commit** unless the calling workflow commits (e.g.
  `/next-deal-do-task` commits it with the task).
- **Ids:** `F02-TC01`, the next free number. Never renumber, never reuse an
  id, not even a deleted one.
- **No real accounts.** Write "Signed in as an Owner", never an email or
  password. Fake emails use `@example.invalid`.
- **Expected results must be observable:** exact text, URL, order, size,
  colour, focus, a request sent or not. Not "it works".

## Step 1. Gather inputs

1. Resolve the target:
   - Feature `F02`: `specs/features/02-*/`.
   - Task `F02 T3`: the task text in `tasks.md`, and the diff if the task's
     branch exists (`git diff origin/main...HEAD` in its worktree).
   - PR: `gh pr view <n> --json title,body,headRefName,files` and
     `gh pr diff <n>`.
2. Read `spec.md`: status (a `draft` spec may still change: say so), the
   requirement ids (`AUTH-R19.5`, non-functional `AUTH-N1`), Pages and Open
   questions. Read `design.md` for UI decisions, and
   `specs/product/pages.md` and `specs/system/ui.md` for the screens and
   patterns.
3. Exact UI text from `apps/web/messages/en.json` (labels, buttons, errors,
   toasts). Cases that quote the catalogue don't drift from the UI.
4. The existing `test-cases.yml`: its sections, style and which ACs are
   already covered. Update a case whose behaviour changed instead of adding
   a near-duplicate.

## Step 2. Choose the cases

In this order; stop once each item is covered once:

1. **UI-facing ACs:** one case per AC (or a tight group of related ones),
   happy path first. An AC that is API- or infra-only is proved by a Vitest
   test named after it; skip it here and list it in the report.
2. **Roles and org scoping:** a role that can act and one that can't; data
   of another organisation never shows (seed it with SQL in preconditions if
   the UI can't make it).
3. **States** the changed UI can be in: empty, one, many; validation error
   (inline under the field, linked by `aria-describedby`, no native browser
   bubble); API or Cognito error (destructive alert above the actions);
   loading (spinner and disabled button, skeletons); long text.
4. **Widths:** 360, 768 and 1280 for layout changes; no sideways scroll.
5. **Keyboard and a11y:** Tab order, visible focus, Enter/Escape on menus and
   dialogs, focus after an error or a dialog closes.
6. **Regression:** one quick check of another screen that uses changed
   shared code.

Skip a category the change doesn't touch. Don't invent cases for code that
didn't change.

## Step 3. Write the cases

The schema is checked by `tools/browserstack/src/cases.ts` (strict: no other
keys):

```yaml
  - id: F02-TC07
    section: Team members          # sub-folder in BrowserStack; reuse existing names
    title: Invite a colleague as a Member
    priority: High                 # Low | Medium | High | Critical
    covers:
      - TEN-R4.1                   # ids from spec.md, at least one
    preconditions: Signed in as an Owner of an organisation with no pending invitations.
    steps:
      - Open /app/settings/team
      - Click Invite
      - Enter a@example.invalid, pick Member, click Send invitation
    expected:
      A toast says 'Invitation sent.' The list shows a@example.invalid as Member, Pending.
```

- **Next free id:** one more than the highest ever used, including deleted
  ones and other open PRs:
  `git log -p --all -- <file> | grep -oE 'F02-TC[0-9]+' | sed 's/.*TC//' | sort -n | tail -1`;
  check `gh pr list` for an open PR that also adds cases to this feature.
  At least two digits (`TC07`, `TC100`).
- **New file:** copy the header comment and layout from
  `specs/features/01-auth-and-app-shell/test-cases.yml`, with the feature
  id changed; `folder: F02 <name from the folder, sentence case>`.
- **Priority:** Critical = sign-in, data leaking across organisations or
  security; High = the AC's main path; Medium = errors and edge states;
  Low = cosmetic.
- **Steps:** one action each, the UI's own labels, routes like `/sign-up`.
  No component or file names.
- **Preconditions:** sign-in state, role, organisation, data, and earlier
  cases it depends on ("F02-TC06 passed").
- **Removing a case:** delete it from the file; its id stays retired.
  BrowserStack keeps the old case (the sync never deletes): say so in the
  report.

## Step 4. Validate

From the repo root (Node 24):

```bash
env -u BROWSERSTACK_API_KEY node tools/browserstack/src/cli.ts sync-cases --dry-run
pnpm exec prettier --write specs/features/<NN>-*/test-cases.yml
pnpm exec prettier --check specs/features/<NN>-*/test-cases.yml
```

The dry run lists every case and fails on a schema error or a duplicate id.
Also check each `covers` id exists in the feature's `spec.md`
(`grep -c 'TEN-R4.1' specs/features/02-*/spec.md`).

## Step 5. Where the edit goes

- From `/next-deal-do-task` or `/next-deal-address-pr-feedback`: that task's
  worktree; the caller commits it with the task.
- Alone: the open branch's worktree for this work if one exists. Otherwise
  never touch Vu's checkout: `git worktree add -b phase-<n>/<fNN>-test-cases
  .claude/worktrees/<fNN>-test-cases origin/main`, edit there, leave it
  uncommitted, and offer to commit
  (`[P<n>] F02: Add manual test cases for <what>`) and open a PR.

## Step 6. Report (Vietnamese, short)

- A table `Id | Title | Covers | Priority`, marked new or changed.
- ACs not covered here and why (API-only, proved by Vitest `<test name>`).
- The dry-run result and the file path.
- Offer to run them: `/next-deal-browser-test F02-TC07..TC12`.

## Anti-patterns

- One case per file or per component instead of per behaviour.
- Vague steps ("check the page") or results ("displays correctly").
- Text that differs from `en.json` (the run then reports a false mismatch).
- Reusing or renumbering ids; editing cases in BrowserStack (the sync
  overwrites them).
- Real emails, passwords or account names in cases.
