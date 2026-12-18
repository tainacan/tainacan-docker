# Sprint 20 — Abilities review fixes (PR #1337)

**Status:** active
**Work breakdown:** review feedback on `tainacan/tainacan` PR #1337
**Depends on:** —

## Goal

Turn the `CHANGES_REQUESTED` review on PR #1337 (`Tainacan abilities`) into a
review-passing diff: fix the twelve inline comments, honour the two broader asks,
and re-request review with the changes documented.

## Scope

Twelve inline review comments from mateuswetah, grouped into work items:

| # | Fix | File |
|---|---|---|
| 1 | Wrap category labels/descriptions in `__()` | `class-tainacan-abilities-categories.php` |
| 2 | Comment out / remove the two empty categories until shipped | `class-tainacan-abilities-categories.php` |
| 3 | Resolve the lone `tainacan` parent-category smell (hierarchical vs multi-category) | `class-tainacan-abilities-categories.php` |
| 4 | Mark `tainacan/rest-request`, `importer-session-run`, `item-set-document` `destructive: true` | `class-tainacan-abilities-registry.php` |
| 5 | Surface controller `error_message`/`errors` in the ability error; keep `response` on the workflow failure entry | `class-tainacan-ability-bridge.php` |
| 6 | `attachment-get`: authorize like `GET /wp/v2/media/{id}` (parent item read when `post_parent` set) + subscriber test | `class-tainacan-ability-media.php` |
| 7 | `item-create-with-metadata`: create as draft, set document+metadata, then apply status in a follow-up; return id+error on failure + required-metadatum test | `class-tainacan-ability-workflows.php` |
| 8 | `batch-items-create`: report per-row metadata/document failures (index + item_id), do not treat the row as clean + test | `class-tainacan-ability-workflows.php` |
| 9 | Enforce the 50MB cap via `limit_response_size` in `wp_safe_remote_get()`, reject truncated bodies | `class-tainacan-ability-media.php` |
| 10 | Read the size cap from a WP/PHP constant, not a hardcoded value | `class-tainacan-ability-media.php` |
| 11 | Answer the registry discussions: private/pending dedicated vs generic status (`:293`), workflow vs non-workflow (`:1068`), ability-level vs REST permission (`:1246`) | `class-tainacan-abilities-registry.php` |

Broader asks:

- Split the `api/endpoints` fixes into a separate PR (the item fix already
  conflicts with `develop`).
- Fix the blank `Closes #` in the PR body to reference #1271.

## Acceptance criteria

- All twelve comments either fixed in code or answered with a recorded decision.
- New tests for the auth, workflow ordering, and batch failure paths (items 6–8).
- `make test` green; PHPCS clean on changed files.
- The `api/endpoints` fixes land in their own branch/PR, not this one.

## Gate plan

| Gate | Check |
|---|---|
| 1 | `make guard` clean; `make assets` no-op; plugin loads and reports `TAINACAN_VERSION` |
| 2 | `make test` green; `phpunit --filter Test_Abilities` green; new subscriber/required-metadatum/batch tests present and passing |
| 3 | Commit in `tainacan/` with `sprint-20:` prefix; sprint page updated; one line in `activity-log.md`; board flipped |

## Exit criteria

PR #1337 re-requested for review with every comment addressed or answered, and
the `api/endpoints` fixes living in a separate PR off `develop`.

## Execution log

### 2026-12-15

- Restored the plugin clone's git metadata: the `.git` file was a stale
  submodule pointer, so git reported "not a git repository". Re-linked to
  `origin` and fetched every branch/tag, with a full working-tree backup first.
- Addressed all twelve inline comments across the five abilities source files,
  plus three regression tests: subscriber `attachment-get`, publish-after
  required metadata, and batch partial-row failure.
- The i18n change surfaced a second defect: category labels lived in a class
  constant, and constants cannot contain `__()`, so `CATEGORIES` became a
  static `categories()` method.
- Tainacan's `required` metadatum flag is the domain string `yes`/`no`, not a
  boolean; the ability schema advertises it as boolean, which the real route
  rejects. The required-metadatum test creates the metadatum through the entity
  factory instead.
- Gate 2 green: full suite `OK (449 tests, 4941 assertions)`; abilities subset
  `OK (48 tests, 776 assertions)`.
- Committed `sprint-20:` (8f137ded8), pushed to `feature/abilities`, fixed the
  PR body `Closes #` → `Closes #1271`, and posted a review-response comment.

### 2026-12-18 (stacked on #1462)

- Addressed the #1462 review: added the two leak regression tests the reviewer
  asked for (`test_create_taxonomy_does_not_leak_previous_fields`,
  `test_create_term_does_not_leak_previous_fields`) and pushed to
  `fix/rest-validate-and-reset-entities`.
- Rebased `feature/abilities` onto `fix/rest-validate-and-reset-entities` and set
  PR #1337's base to that branch, so #1337's diff is only the abilities commits
  and the suite is green again (the taxonomy/term reset now comes from the base).
- Once #1462 merges into `develop`, retarget/rebase #1337 onto `develop`.
