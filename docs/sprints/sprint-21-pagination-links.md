# Sprint 21 — REST pagination Link headers (PR #1391)

**Status:** planned
**Work breakdown:** land `tainacan/tainacan` PR #1391
**Depends on:** —

## Goal

Land PR #1391 (`Feat/1225 rest pagination links`), which adds RFC 8288 `Link`
headers (`rel="next"` / `rel="prev"`) to paginated Tainacan REST responses.

## Scope

The code is already written and CI is green (13/13 PHP/WP matrix jobs). The
remaining work is review-side:

- Reconcile the branch with `develop` if it has drifted.
- Respond to the reviewer ping comment on the PR.
- Verify the emitted `Link` headers against the real endpoints (collections,
  items, attachments, logs, taxonomies, terms), including the `offset` direction
  fix for term pagination.
- Keep the existing `X-WP-Total`, `X-WP-TotalPages`, `X-WP-ItemsPerPage` headers
  unchanged.

## Acceptance criteria

- Branch merges cleanly onto `develop`.
- A manual or scripted check shows correct `rel="next"` / `rel="prev"` on the six
  list endpoints, with no regressions in the existing pagination headers.
- PR is approved or merged.

## Gate plan

| Gate | Check |
|---|---|
| 1 | `make guard` clean; plugin loads |
| 2 | `make test` green; pagination header smoke on a running stack |
| 3 | Commit prefix `sprint-21:` if anything changed; activity-log line; board flipped |

## Exit criteria

PR #1391 merged (or handed back to the reviewer with the ping answered and CI
green).

## Execution log

### 2026-12-15

- The PR's head branch had been deleted from GitHub, leaving the PR open but
  pointing at a removed ref (`git/refs/heads/feat/1225-rest-pagination-links` →
  404) while `gh` still reported it `MERGEABLE` from a stale cache.
- Recovered the three commits via `refs/pull/1391/head` and rebased them onto
  current `develop` (`76042e6ee..origin/develop`) — clean, no conflicts.
- Recreated `feat/1225-rest-pagination-links` and pushed it, so the PR is now
  based on current `develop` and `mergeable: true`. CI re-runs against the new
  head; the merge stays `blocked` only on the required review.
- Responded to the reviewer ping with the restoration note.
