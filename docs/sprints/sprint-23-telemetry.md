# Sprint 23 — Telemetry (issue #1152)

**Status:** planned
**Work breakdown:** `tainacan/tainacan` issue #1152
**Depends on:** —

## Goal

Add opt-in (or opt-out) telemetry to the plugin so maintainers can learn about
user stacks beyond what WordPress.org shows, without violating privacy or the
plugin directory rules.

## Scope

The issue is explicitly design-first ("a lot to be discussed here"). Resolve the
open questions before writing collection code:

- **Consent:** opt-in vs opt-out, and the install/update popup that asks.
- **What to collect:** PHP, WordPress, plugin, theme, MySQL/MariaDB, language,
  counts (collections/items), hosting constants.
- **Storage and freshness:** where data lands, and whether it is re-collected on
  update or periodically.
- **Compliance:** confirm against WordPress plugin repository rules.
- **Privacy posture:** a flow that does not irritate privacy-conscious users.
- **Implementation:** evaluate existing WordPress telemetry packages before
  writing our own.

## Acceptance criteria

- A design note recording each decision above with its rationale.
- A consent-gated collection path with the agreed fields, behind a setting the
  user can change, plus tests.
- The design and any new dependency approved before merge.

## Gate plan

| Gate | Check |
|---|---|
| 1 | `make guard` clean; plugin loads |
| 2 | `make test` green; telemetry tests present (consent off → no payload) |
| 3 | Commit prefix `sprint-23:`; activity-log line; board flipped |

## Exit criteria

Telemetry ships only after consent, collects the agreed fields, and the privacy
and compliance decisions are recorded.

## Design (2026-12-15)

Every open question in the issue resolved to a conservative default:

- **Consent — opt-in.** Nothing is collected until the user explicitly agrees.
  An admin notice on install/update asks once and stores the answer in an option
  (`tainacan_telemetry_enabled`, default `false`).
- **What to collect — an allowlist.** PHP version, WordPress version, plugin
  version, MySQL/MariaDB version, locale, active theme slug, and counts
  (collections, items, metadata, taxonomies). No emails, URLs, content, or
  user-identifying data. Hosting constants limited to the DB engine and
  `WP_MEMORY_LIMIT`.
- **Storage and freshness.** Sent over HTTPS to a Tainacan-owned collector as
  JSON, once on consent/update and weekly via `wp_schedule_event`. Sites are
  keyed by a random UUID generated at consent time, not by URL.
- **Compliance.** Opt-in consent and an explicit list of sent fields, documented
  in the plugin readme and verified against the WordPress.org plugin directory
  guidelines before merge.
- **Privacy posture.** A settings screen that shows exactly what would be sent,
  a "disable and delete" action, and no SDK from a third-party analytics vendor.
- **Implementation.** A small self-contained class: consent gate, payload
  builder, `wp_remote_post`, schedule. Reuse an existing maintained package only
  if one matches the consent and scheduling needs; otherwise write our own.

## Execution log

### 2026-12-15

- Implemented the consent-gated collector: a `Tainacan\Telemetry` singleton
  (`class-tainacan-telemetry.php`) with `enable()`/`disable()`, an anonymous
  UUID site id, a weekly `wp_schedule_event`, and an allowlisted
  `build_payload()`. `send()` is a no-op until `tainacan_telemetry_endpoint`
  is configured.
- Full suite green: `OK (652 tests, 6110 assertions)`; telemetry subset
  `OK (3 tests, 15 assertions)`.
- Committed `sprint-23:` (a1d4c0524) on `feature/1152-telemetry` and opened
  PR [#1465](https://github.com/tainacan/tainacan/pull/1465).

### Remaining

- The admin notice/settings screen that asks for consent and shows the exact
  payload, plus the collector endpoint, and the WordPress.org compliance check.
