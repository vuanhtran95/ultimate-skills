# Docs decision (next-deal-do-task Step 3.4 / Step 4.6)

In next-deal the spec is part of the code: a behaviour change without a spec
change is incomplete. Beyond that, write docs **only when a future developer
or agent would otherwise have to rediscover something that isn't obvious from
the code**. Every doc hunk counts in the diff and must be tagged `D<n>` in the
minimal-diff pass.

## Always (every task or fix)

- Tick `T<n>` in the feature's `tasks.md`, in the same commit as the code.
  Tick § Verify rows only when this change proves them.
- Update any spec or doc this change makes wrong. That is mandatory.

## When to write what

| Doc | Write or update it when (any one is enough) | Where |
|---|---|---|
| **Feature spec** | An AC is wrong, missing or ambiguous for what was built · a bug shows behaviour the spec never stated · a requirement is dropped (strike it through with the reason; never delete or renumber) | `specs/features/NN-name/spec.md`: the AC (next free id) and a row in its **Change log** (date, what, why, "found in T<n>" or "found in F01-TC34") |
| **Feature design** | A decision the design didn't make (endpoint shape, data model, library, page structure), with the rejected alternative · the design is contradicted by what had to be built | `design.md`: a new or changed `<CODE>-D<n>` decision |
| **Feature status** | The draft rule was overridden by Vu (`draft` → `ready`) · the first task starts (`ready` → `in-progress`) · the last task and Verify are done (`done`) | front matter of `spec.md`/`tasks.md` **and** the index in `specs/README.md` (keep both in sync) |
| **Living system spec** | The change alters how the system behaves now: entities or fields (`domain-model.md`), endpoints, errors or DTO rules (`api-contract.md`), roles, permissions or row rules (`auth-and-tenancy.md`), job types or messages (`async-jobs.md`), tests, CI or logging (`quality.md`), tokens, components or page patterns (`ui.md`) · a feature closes (mark its parts built) | `specs/system/*.md` |
| **Pages** | A route is added, renamed or removed, or a feature closes | `specs/product/pages.md` |
| **Glossary** | A domain word now appears in code names, UI text or ACs and isn't in the glossary | `specs/glossary.md` |
| **Manual test cases** | UI behaviour is added or changed · a run found that a case's text no longer matches the UI | the feature's `test-cases.yml`, via `/next-deal-test-cases` (next free id, never reuse one; `covers` lists the AC ids) |
| **Developer docs** | The change alters a documented setup, flow or checklist: the frontend/backend split or the endpoint checklist (`frontend-backend.md`), architecture (`architecture.md`), AWS resources or costs (`infrastructure.md`), phase status (`phases.md`) | `docs/*.md` |
| **CLAUDE.md / README.md** | A new convention every change must follow, a new root script, or a changed setup step | `CLAUDE.md` (keep it short; details go in the docs it links to), `README.md` |
| **Why-comment** | A non-obvious rule or workaround in the code itself (for example "Amplify passes a `URL`, not a string") | Inline, one or two lines, only at that spot |

Don't write docs for: what the code obviously does, test plans (they live in
the PR), process notes from the scratch folder, or anything an existing doc
already covers (update that one instead). Don't create new doc folders or ADR
files: decisions go in `design.md`.

## Content rules

- Follow `specs/README.md` style: YAML front matter (`id`, `title`, `status`,
  `updated`), plain present-tense sentences, tables for anything with more
  than two attributes, files under ~400 lines. Bump `updated` on every spec
  file you change.
- New ACs use EARS form ("When ..., the web app shall ..."), one behaviour per
  sentence, exact UI text or HTTP status when it matters.
- Source it from `brief.md`, `acs.md` and `research.md`, but **write it for the
  repo**: no scratch dumps, no agent process notes.
- Never include secrets, tokens, emails, account or pool ids, `.env` values or
  personal data. Use generic examples (`user@example.com`).
- Use glossary words. Refer to code by path, not line number.
- Docs must match the **final** code. Re-check them after the Step 6 audit
  fixes, then `pnpm exec prettier --write <doc files>`.
