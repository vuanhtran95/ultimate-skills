# Sources

## next-deal docs to read for a review

Paths are relative to `~/git/next-deal-workspace/next-deal`. Read the first
group every time, the rest when the diff touches that area.

| Doc | When | What it gives the review |
|---|---|---|
| `CLAUDE.md` | always | Conventions, commit tags, two-repo rule |
| `specs/constitution.md` | always | Rules C1–C18; a broken one is Blocking |
| `specs/README.md` | always | The spec workflow and feature index |
| `specs/features/NN-name/{spec,design,tasks}.md` | always | ACs by id, decisions, the task and its Verify list |
| `specs/features/NN-name/test-cases.yml` | UI changes | Manual cases to reuse in Phase 4 |
| `specs/glossary.md` | domain terms | Product names to use (C17) |
| `specs/system/ui.md` | web UI | Tokens, components, page patterns, rules |
| `docs/frontend-backend.md` | endpoints, client, forms | Request flow, DTO rules, endpoint checklist (§8) |
| `specs/system/auth-and-tenancy.md` | auth, org, cookies | Guards, `x-org-id`, `active-org` cookie, AUTH-D4 |
| `specs/system/api-contract.md` | endpoints | The endpoint catalogue |
| `specs/system/domain-model.md` | schema | Models, org ownership |
| `specs/system/quality.md` | tests, logging | Test levels, traceability, CI gates, logging rules |
| `specs/system/async-jobs.md` | jobs, AI tasks | Task catalogue (must match the AI contract) |
| `docs/architecture.md`, `docs/infrastructure.md` | infra, CDK | Deployment and cost choices |
| `docs/phases.md` | commit tags | Current phase |
| `../next-deal-ai/specs/contract.md` | cross-repo changes | Queues, sync API, chat stream, callbacks |

## Review method

- Google Engineering Practices, "What to look for in a code review" and "How
  to write code review comments": design first, whole-file context, "would the
  tests fail if the code broke", comment on code not people.
  https://google.github.io/eng-practices/review/
- obra/superpowers `requesting-code-review` and `receiving-code-review`:
  severity calibration, `file:line` + why + fix, explicit verdict, verify
  against the codebase before asserting, YAGNI.
  https://github.com/obra/superpowers
- Conventional Comments: blocking vs non-blocking labels.
  https://conventionalcomments.org/
