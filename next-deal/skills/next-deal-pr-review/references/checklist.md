# Deep review checklist (next-deal)

Part A is used in Phase 2 (business logic), Part B in Phase 3 (coding
standards). Finish Part A first. Skip sections the diff doesn't touch. Rule ids
in brackets point at `specs/constitution.md` (C1–C18).

# Part A. Business logic (Phase 2)

## 1. Design & fit
- Does the change live in the right place: `libs/ui` (generic, data-free,
  strings as props), `apps/web/src/components` (knows routes, messages, API),
  `apps/api/src/<module>`, `libs/data`, `libs/shared` (only when both sides
  would duplicate code)?
- Does it reuse an existing helper, pattern or component instead of adding one?
- Does it do the task in `tasks.md`, and only that? Unrelated refactors mixed
  into a behaviour change are Scope items.
- Does it follow `design.md`'s decisions? A different approach needs the design
  updated in the same PR.

## 2. Business rules
- **Intent match:** every AC the PR claims has implementing code. List ACs with
  none.
- **Unspecified behaviour:** where the spec is silent, the PR should have
  changed the spec, not guessed (C12).
- **Boundaries:** empty list, one item, many items, null vs missing field,
  empty or whitespace-only string (the API trims, `common/trim.ts`), very long
  text, dates across timezones, last page.
- **State transitions:** create → edit → cancel → re-open; form reset after
  success; double submit (`SubmitButton` pending state); back button after a
  redirect.
- **Removed behaviour:** diff the base. Was a guard, `revalidatePath`, toast,
  redirect or error mapping dropped?
- **Callers:** every changed signature, DTO field, return shape or prop still
  works at all call sites, including the generated client's users.
- **Cross-repo:** a change to queues, `/v1/sync/*`, chat stream or tool
  callbacks must match `next-deal-ai/specs/contract.md` and start with a
  contract PR there. AI task names match `specs/system/async-jobs.md`.

## 3. Tenancy & auth
- **Identity is not authority (C7):** no role or organisation taken from the
  body, query or a client-set value. The org comes from the `x-org-id` header,
  checked against `Membership` by `ActiveOrgGuard`.
- **Every request checked server-side (C8):** new routes are not `@Public()`
  or `@NoActiveOrg()` unless the spec says so. UI hiding is never the control.
- **Org scoping:** every query on a model with `organisationId` is scoped to
  the active org (service filters today, AUTH-D4; ZenStack row policies from
  F02). Look for `findUnique({ where: { id } })` on an org-owned model with no
  org condition, and for ids from the URL used without that check.
- **Isolation test (C9):** a new or changed org-owned model has an
  integration test proving another org can neither read nor change it.
- **Elevated access (C10):** `systemDb` only in the worker, JIT provisioning in
  `AuthService`, or the admin area.
- **Web side:** server code calls the API through `@/lib/api/server` (adds
  `Authorization` and `x-org-id`); importing `@next-deal/api-client` directly
  in server code sends calls with no token (401). The `active-org` cookie is
  httpOnly and set only after `GET /me/organisations` confirms membership.
  Route rules live in `src/proxy.ts` / `lib/route-rules.ts`.

## 4. Data, API & state
- Request DTOs validate every field (`class-validator`); the global
  `ValidationPipe` (`whitelist`, `forbidNonWhitelisted`, `transform`) strips the
  rest. Path params use pipes (`ParseUUIDPipe`).
- Responses are DTOs built with a ZenStack `select`, never raw models (C4):
  no `cognitoSub`, internal flags or relations leak.
- Errors use Nest exceptions with the status the spec names; the web maps them
  with `apiErrorDetails(err)` into the form.
- Server actions: `revalidatePath` on the right path after a write; `redirect`
  outside `try/catch` (it throws); return `{ status, messages }` for 4xx.
- Client hooks: mutations invalidate the right query keys
  (`getXxxQueryKey()`); no unstable args causing refetch loops.
- Schema change: a new migration, never an edited applied one (C5); defaults
  and nullability safe for existing rows.
- New env var: declared in `apps/api/src/config/env.ts` and `.env.example`
  (C6); `NEXT_PUBLIC_*` added to the web build target's `env` inputs.

## 5. React & Next.js correctness
- Server vs client components: `'use client'` only where needed; no server-only
  module (`@/lib/api/server`, `next/headers`, Amplify server context) imported
  into a client component.
- Hook dependency arrays; effects clean up; state copied from props going
  stale; stable list keys.
- Controlled vs uncontrolled inputs; react-hook-form `register` names match the
  Zod schema.
- `loading.tsx` with `Skeleton`s of the content's size on routes that fetch;
  `EmptyState` for empty lists.

## 6. Error handling & UX states
- Loading, empty, error and success all handled. Page-level errors use an
  `Alert` with a retry, not a blank page; form errors use `FormAlert` and field
  messages; success uses a `toast`.
- Errors are not swallowed (`catch {}` with nothing, defaults hiding a failed
  request).
- Destructive actions confirm with `AlertDialog`.
- Accessibility (quality.md): every control has a visible label, errors are
  announced next to the field, keyboard works, focus is visible, colour is
  never the only signal.

## 7. Security
Use `security-checklist.md`. Report only issues with a source → sink → impact
chain.

## 8. Behavioural tests
- Tests added or updated in the same PR for changed logic.
- Every claimed AC has a test whose name starts with its id, or a `(manual)`
  Verify item.
- Each test would fail if the behaviour it names broke (not only "a mock was
  called", not a render with no assertion).
- Reachable edge cases from §2 have a test. Tenancy changes have an
  `*.int.spec.ts`.

# Part B. Coding standards (Phase 3)

Only flag what lint, Prettier and typecheck don't catch.

## 9. Architecture (constitution)
- `apps/web` never imports `@next-deal/data` or talks to Postgres (C1).
- No hand-written `fetch`/axios to the API from the web app; only the
  generated client (C2).
- Generated files (`libs/data/src/generated`, `libs/api-client/openapi.json`,
  `libs/api-client/src/generated`) not edited by hand, and regenerated in the
  same PR as the controller, DTO or schema change (C3). Run `pnpm api:generate`
  / `pnpm db:generate` in the worktree and check `git diff --exit-code`.
- Every handler has `@ApiOkResponse` / `@ApiCreatedResponse` /
  `@ApiAcceptedResponse` with a DTO type; DTO fields have `@ApiProperty`, with
  explicit `type` for arrays, enums and nullables (C4). Handler names drive
  client names (`disputesGet`).
- From F25 on, no model SDK imported in next-deal (C18).

## 10. Web conventions (CLAUDE.md, ui.md)
- UI from `@next-deal/ui` primitives and patterns (`PageHeader`, `EmptyState`,
  `CenteredCard`, ...) and token utilities. No raw colours, arbitrary values or
  `style` props in `apps/web/src` (lint catches most; check `cn()` strings
  built at runtime). Layout spacing uses steps `1, 2, 3, 4, 6, 8, 12, 16`.
- No global CSS classes; the only stylesheet is `@next-deal/ui/globals.css`.
- A new primitive is added with the shadcn CLI inside `libs/ui`, has a story,
  and a unit test if it has logic. `libs/ui` never imports `next-intl` or the
  API client.
- A changed token or variant updates `specs/system/ui.md` in the same PR.
- Every visible string comes from `apps/web/messages/en.json` through
  next-intl (AUTH-R17.1), including `aria-label`s, toasts and error messages.
- Forms: react-hook-form + Zod with `TextField` / `FormAlert` /
  `SubmitButton` from `src/components/form`; server-action forms use
  `validateOnSubmit` and `noValidate` so errors show under the fields, not as
  the browser bubble.
- Page patterns follow ui.md (form `max-w-xl`, actions bottom-right with the
  primary last, Cancel `variant="outline"`, one `default` button per area,
  icon-only buttons with `aria-label`, status badges from one helper per enum).

## 11. API & data conventions
- Endpoint follows the checklist in `docs/frontend-backend.md` §8 (spec in
  design.md, DTOs, service with `select`, controller, tests, regenerate).
- Schema changes edit `schema.zmodel`, then `db:generate` and
  `db:migrate --name <change>`; the migration is committed.
- Logging: structured, user ids not emails; never tokens, bodies, file
  contents or presigned URLs (quality.md Logging, C11).

## 12. Tests, commits, docs
- Vitest only. Web tests in `apps/web/specs/*.spec.ts(x)`; API and lib unit
  tests next to the code as `*.spec.ts`; integration tests `*.int.spec.ts`.
  Test names start with the AC id (`it('AUTH-R2.1 rejects ...')`) (C14).
- Tasks run through Nx (C15); no new scripts that bypass it.
- Commit subjects carry the phase tag `[P<n>] <feature> <task>: ...`
  (`[AI-P<n>]` in next-deal-ai); CI's `commit-tags` job rejects others.
- The task box in `tasks.md` is ticked in the commit that does the task.
- Behaviour change → spec change in the same PR (C12). A finished feature
  updates `specs/system/*`, `specs/product/pages.md` and the index in
  `specs/README.md`. Changed UI behaviour updates `test-cases.yml` (new ids,
  never reused).
- Neutral naming: no real company or product names (C17); use the glossary.
- Comments explain why; no stale comments or leftover TODOs.

## 13. Minimal diff & simplicity (reported only)
Each item needs proof, and its fix makes the diff smaller.
- **Untagged hunks:** a hunk no AC, root cause, test or required update needs:
  drive-by refactor, rename, reorder, format-only churn, unrelated fix.
  Generated files, the migration, spec and `tasks.md` updates are required,
  not scope creep.
- **Reuse:** a new helper, hook, component or DTO that duplicates one in
  `libs/ui`, `apps/web/src/lib`, `apps/web/src/components`, `libs/shared` or
  the same module (cite `file:line`).
- **Needless abstraction:** used exactly once where inlining is clearer, or a
  wrapper that only forwards props.
- **Speculative surface (YAGNI):** new props, params, options, exports or DTO
  fields nothing uses (`rg` shows 0 callers).
- **Dead or leftover code:** unreachable branches, `console.log`,
  commented-out code, debug flags.
- **Efficiency the change introduced:** duplicate requests for the same data,
  a server component fetching in a loop, N+1 queries, an effect re-running
  every render. Only when measurable or provable.
- **Test bloat:** duplicated cases that add no AC coverage.
