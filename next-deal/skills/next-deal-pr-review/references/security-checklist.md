# Security checklist (next-deal)

Shared by `/next-deal-pr-review` (Phase 2, security pass),
`/next-deal-address-pr-feedback` (audit) and `/next-deal-do-task`. Check only
what the diff touches. Report only issues with a concrete exploit path from an
attacker-controlled input to a harmful effect, the same bar as
`/security-review`. Leave out theoretical hardening, DoS, rate limiting,
missing headers and issues that exist only in tests or mocks.

## 1. Tenancy & authorisation (API) — Blocking when reachable
- A new controller or route is `@Public()` or `@NoActiveOrg()` without the spec
  saying so → unauthenticated or org-less access.
- The org or role comes from the body, query or a header other than
  `x-org-id`, or is trusted without `ActiveOrgGuard`'s `Membership` check (C7,
  C8).
- A query on an org-owned model by id alone (`where: { id }`) with no org
  condition: a member of org A reads or changes org B's row by guessing an id.
  Until F02's row policies, services must filter by the active org (AUTH-D4).
- `systemDb` (policy bypass) outside the worker, JIT provisioning in
  `AuthService` or the admin area (C10).
- A permission check done only in the UI (button hidden) with no matching
  check in the API.
- Mass assignment: a request DTO accepting `organisationId`, `role`,
  `createdById`, `status` or other server-owned fields.

## 2. Auth tokens, sessions & cookies
- The API verifies the Cognito access token in `AuthGuard` through
  `TokenVerifier`; the test verifier must never be importable from production
  code (quality.md). No new path that accepts an unverified or ID token.
- Tokens are not copied into `localStorage`, `sessionStorage`, URLs, query
  strings, logs, error messages or props sent to the client.
- The `active-org` cookie stays httpOnly and `sameSite: lax`, and is set only
  after `GET /me/organisations` confirms membership. Browser JS never reads it.
- The `/backend/[...path]` route handler forwards only to the API base URL; the
  path can't escape to another host (`//host`, absolute URL, encoded slashes).
- Server actions are public POST endpoints: each one re-derives the user and
  org on the server and never trusts hidden form fields for identity or ids
  that pick another org's data.

## 3. Redirects & navigation
- Any `redirect` / `next` / `returnUrl` value from the URL or a form goes
  through `safeRedirect` (`apps/web/src/lib/safe-redirect.ts`, AUTH-R8.4)
  before `redirect()`, `router.push` or `NextResponse.redirect`. New code that
  builds a redirect target from input without it is an open redirect.
- `href` / `src` built from API or user data: only `http(s):` or relative
  URLs; no `javascript:` or `data:`.
- `target="_blank"` to external or user-supplied URLs has
  `rel="noopener noreferrer"`.

## 4. Injection
- XSS: `dangerouslySetInnerHTML`, `innerHTML`, `eval`, `new Function`, a
  markdown or rich-text renderer with HTML on. Any new use needs sanitising and
  a reason. User text in next-intl messages goes through placeholders, not
  string concatenation into rich text.
- SQL: queries go through ZenStack / Kysely builders. Raw SQL (`sql` template,
  `$queryRaw`, `executeRaw`) built with string concatenation of input is
  Blocking; tagged templates with bound parameters are fine.
- CSV/Excel export of user values starting with `= + - @` (formula injection),
  only when the export is new.
- Prompt injection (next-deal-ai): user document text never decides which tool
  runs or which org's data a tool callback reads; callbacks are checked against
  the task's org.

## 5. Files & uploads (F04)
- `POST .../documents` validates size and content type against the spec;
  the file name is not used in an S3 key or HTML unescaped (path traversal,
  XSS).
- Upload keys and download URLs are scoped to the org (`org/<orgId>/...`); a
  user can't request a key or `GET /documents/:id/download` for another org's
  document.
- Downloads only for `CLEAN` documents; presigned URLs short-lived (5 minutes)
  and never logged.
- Identity-pool credentials let the browser write only its own upload prefix,
  never read the private bucket.
- User-uploaded HTML or SVG is never rendered inline on the app origin.

## 6. SSRF & outbound calls
- A URL, host or path from user input used in a server-side request (axios,
  `fetch`, the route handler, webhooks, the AI service callbacks) without an
  allowlist → requests to internal services or cloud metadata.
- The API base URL and next-deal-ai URLs come from validated config, never
  from input.

## 7. Secrets & data exposure
- `NEXT_PUBLIC_*` values are baked into the public bundle: only public values
  (the Cognito pool and client ids are public by design). No secret, private
  key or server URL that should stay internal.
- No secrets, tokens, passwords or real emails in code, tests, fixtures,
  `.env.example`, seed data, test-cases.yml or the PR body.
- New env vars are validated in `apps/api/src/config/env.ts` (C6); a missing
  secret stops the process instead of falling back to a default.
- Logs: user ids, not emails; never tokens, request bodies, file contents or
  presigned URLs (C11, quality.md Logging). Error responses don't leak stack
  traces, SQL or other orgs' data.
- Response DTOs don't expose `cognitoSub`, internal flags or other orgs'
  records through relations.

## 8. Dependencies, build & CI
- `package.json` / `pnpm-lock.yaml`: every new package is needed, maintained,
  spelled right (typosquatting) and pinned like its neighbours. Flag
  `postinstall` scripts from new packages.
- `.github/workflows/*` changes: no secrets echoed, no `pull_request_target`
  with checkout of PR code, minimal `permissions`.
- `libs/infra` (CDK): no public buckets, no `*` IAM actions or resources the
  spec doesn't need, no paid resource added without Vu agreeing ($5 budget).

## Reporting format
Every security finding gives: **source** (the attacker-controlled input) →
**sink** (`file:line`) → **impact** → **fix**. If you can't name all four,
drop it.
