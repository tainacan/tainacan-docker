---
type: working
tags: [sprint, plan, github, pr, review, abilities, mappers, telemetry, pagination]
created: 2026-12-15
updated: 2026-12-15
source: tool-output
confidence: high
status: active
related:
  - ../episodic/2026-11-05-sprint-12-retrieval.md
---

# Working memory — Tainacan open work sprint plan (Diego Dorgam)

Session goal: turn the work assigned to `diegodorgam` in `tainacan/tainacan` into
a sprinted plan and start executing it. This file is the CoALA working memory:
the task at hand, the current state, and the next action. It is session-scoped
scratch state, not durable knowledge.

## Task state (as of 2026-12-15)

GitHub account in use: `diegodorgam` (personal). `gh` active account has been
switched to it; `diego-dorgam_wwg` is the Grainger work account and must NOT be
used for this work.

Open items assigned to `diegodorgam`:

| Item | Kind | State | Notes |
|---|---|---|---|
| [PR #1391](https://github.com/tainacan/tainacan/pull/1391) | PR | open, REVIEW_REQUIRED | Feat/1225 rest pagination links. 13/13 CI matrix green. No code review yet; one non-blocking ping comment. |
| [PR #1337](https://github.com/tainacan/tainacan/pull/1337) | PR | open, CHANGES_REQUESTED | Tainacan abilities (issue #1271). 12 inline review comments from mateuswetah. Branch `feature/abilities`. |
| [Issue #783](https://github.com/tainacan/tainacan/issues/783) | issue | open | Refactor Mappers — new mappers via UI, disable mappers, WikiData, form-input hooks. Marked "paused" in body. |
| [Issue #1152](https://github.com/tainacan/tainacan/issues/1152) | issue | open | Telemetry — opt-in/opt-out, what to collect, storage, privacy, wp.org rules. Design-first. |

Closed for reference: issues #1285 (watchdog UTC), #1249 (CSV source file),
#1008 (bulk loop); PR #1102 (bulk process reliability).

## Sprint breakdown

| Sprint | Goal | Primary artifact |
|---|---|---|
| 20 | Address PR #1337 review feedback (12 inline comments + split api/endpoints fixes + fix "Closes #1271") | `feature/abilities` branch |
| 21 | Land PR #1391 pagination Link headers (reconcile with develop, respond to ping, keep green) | PR #1391 branch |
| 22 | Design + implement issue #783 Refactor Mappers | new branch off develop |
| 23 | Design + implement issue #1152 Telemetry | new branch off develop |

## Key review facts for sprint 20 (PR #1337)

Twelve inline comments, grouped:

- i18n: `class-tainacan-abilities-categories.php:59` labels/descriptions need `__()`.
- categories: `:58` two empty categories should be commented out until shipped;
  `:58` single `tainacan` category smells like a parent category (hierarchical? multi-category?).
- destructive flags: `class-tainacan-abilities-registry.php:1` mark `tainacan/rest-request`,
  `importer-session-run`, `item-set-document` destructive:true.
- error propagation: `class-tainacan-ability-bridge.php:225` surface controller `error_message`/`errors`
  in the ability error; keep `response` on the workflow failure entry.
- auth: `class-tainacan-ability-media.php:153` `attachment-get` must enforce media read
  (parent item read when `post_parent` set) + subscriber test.
- workflow: `class-tainacan-ability-workflows.php:134` `item-create-with-metadata` publishes before
  metadata/document — create as draft, then publish in follow-up, return id+error on failure + required test.
- workflow: `:268` `batch-items-create` drops per-row metadata/document failures — report index+item_id.
- media: `class-tainacan-ability-media.php:228` 50MB cap runs after full download — pass `limit_response_size`
  to `wp_safe_remote_get()`, reject truncated body.
- media: `:34` read size cap from a WP/PHP constant, not hardcoded.
- registry discussions: `:293` private/pending dedicated vs generic status ability;
  `:1068` workflow vs non-workflow contradiction; `:1246` ability-level vs REST permission check.

Broader reviewer asks: move the `api/endpoints` fixes into a separate PR (the item one
already conflicts with `develop`). PR body `Closes #` is blank — must reference #1271.

## Blockers / environment facts discovered this session

- The plugin clone at `/Users/diegodorgam/projects/tainacan` had a **broken git pointer**
  (`.git` → `gitdir: ../.git/modules/tainacan`, a gitdir that no longer exists).
  **Resolved**: backed up the working tree (53 MB tar in `/tmp`), removed the stale
  pointer, `git init -b develop` + `fetch origin`, `reset --mixed origin/develop`, then
  checked out `feature/abilities` cleanly. The plugin is a standalone clone, not a
  submodule of tainacan-docker (no `.gitmodules`, empty `.git/modules`).
- `TAINACAN_PLUGIN_PATH=../tainacan` in `.env`; the stack mounts `${path}/src` read-only.
- The plugin repo canonical remote is `tainacan/tainacan` (default branch `develop`).
- `gh` active account switched to `diegodorgam` (NOT `diego-dorgam_wwg`).
- Tests run green: `docker compose --profile watch run --rm --no-deps -e
  WP_TESTS_DIR=/tmp/wp-tests/wordpress-tests-lib builder sh -lc 'src/vendor/bin/phpunit'`
  → `OK (449 tests, 4941 assertions)`. Needs `db` up first.

## Next action

1. Sprint 20 done: review fixes pushed to PR #1337; the api/endpoints split is
   PR [#1462](https://github.com/tainacan/tainacan/pull/1462). #1462's review is
   addressed (two leak regression tests added) and #1337 is now stacked on it
   (base = fix/rest-validate-and-reset-entities), so #1337 is green. Once #1462
   merges to develop, retarget/rebase #1337 onto develop. Note: gh account keeps
   getting switched back to diego-dorgam_wwg; switch to diegodorgam + run
   `gh auth setup-git` before pushing.
2. Sprint 21 done: PR #1391's head branch was deleted; recovered the three commits
   via `refs/pull/1391/head`, rebased onto `develop` cleanly, recreated the branch and
   answered the reviewer ping. Awaiting review/merge (CI re-running on the new head).
3. Sprint 22: #1464 now carries the full mappers feature — definitions-as-data +
   disable (19ad77203), backend port (e54479f9f), WikiData input UI (e88783b9b), and
   the mapper admin UI (25517c305 REST_Mappers_Controller + e89e7155c Vue pages/store/
   routes). Only the navigation menu link and optional per-collection mapping UI in
   the metadata page remain. Sprint 23: #1465 (consent-gated telemetry); remaining
   collector endpoint + wp.org check.
