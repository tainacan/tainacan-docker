# Sprint 22 — Refactor Mappers (issue #783)

**Status:** planned
**Work breakdown:** `tainacan/tainacan` issue #783
**Depends on:** —

## Goal

Refactor the mappers subsystem so new mapping standards can be added without
code development, and lay the ground for WikiData interoperability.

## Scope

The issue body lists four operations, with the activity "currently paused". The
first step is a short design pass before implementation:

- **Design:** how a mapper becomes declarative (registering a standard, its
  fields, and its metadata mapping without writing a PHP class), and how that
  differs from the current per-standard mapper classes under
  `Tainacan\Mappers`.
- **Create mappers through the interface** — the admin screen and operation to
  define a mapper.
- **Disable specific mappers** — a toggle so a mapper stops being offered on new
  exports without deleting its definition.
- **WikiData integration** — data exchange/interoperability with WikiData.
- **Form-input hooks** — let a mapper alter how data is entered in the form.

## Acceptance criteria

- A design note recording the declarative model and the WikiData exchange shape.
- At least the create-through-interface and disable-mapper paths working end to
  end, with tests.
- WikiData integration and form-input hooks either implemented or explicitly
  deferred with a recorded reason.

## Gate plan

| Gate | Check |
|---|---|
| 1 | `make guard` clean; plugin loads |
| 2 | `make test` green; new mapper tests present |
| 3 | Commit prefix `sprint-22:`; activity-log line; board flipped |

## Exit criteria

Mappers can be created and disabled without touching plugin code, with the
design record committed alongside.

## Design (2026-12-15)

Current state: a mapper is a PHP class extending
[`Mapper`](../tainacan/src/classes/mappers/class-tainacan-mapper.php) with a
declarative `$metadata` array, registered by
[`Mappers_Handler`](../tainacan/src/classes/mappers/class-tainacan-mappers-handler.php)
through a hardcoded list in `init()` or the `tainacan-register-mappers` action.

The refactor makes the definition the unit, not the class:

1. **Definitions as data.** `register_mapper()` accepts either a class name or a
   plain definition array, and `Mapper` gains a way to be built from that array,
   so a mapper needs no PHP class. Built-ins stay classes for their XML/RDF
   special cases; user-defined standards become data.
2. **Persistence.** User-defined mappers are stored as a custom post type
   `tainacan-mapper` (or an option) holding the definition array. The handler
   loads built-ins plus persisted definitions on `init`.
3. **Disable.** `Mapper::$show_ui` already gates UI/API exposure; a persisted
   per-mapper `enabled` flag is applied as a filter before the REST controller
   and UI read the list. `unregister_mapper()` remains for runtime removal.
4. **WikiData.** Modeled as a mapper whose `prefixes` resolve against
   `https://www.wikidata.org/wiki/Property:` and whose fields carry Wikidata
   property IDs (`P31`, `P1476`, ...). The existing `get_url()`/prefix machinery
   already supports this; the increment is a Wikidata definition plus optional
   value entity-linking.
5. **Form-input hooks.** A definition gains optional per-field `input` hints
   (`metadata_type` suggestion, validator, value resolver) that the item form
   reads to adapt entry. Additive to the definition array; no storage change.

Implementation order: (1)+(3) first — they are small and unlock the issue's core
("new standards without code development"); (4) next; (5) last.

## Execution log

### 2026-12-15

- Implemented (1) definitions-as-data and (3) disable: new `Generic_Mapper`,
  `register_mapper()` accepting arrays, a shared `instantiate()` factory, and
  `disable_mapper()`/`enable_mapper()`/`is_mapper_disabled()` plus the
  `tainacan_mappers_list` and `tainacan_disabled_mappers` filters.
- Full suite green: `OK (653 tests, 6108 assertions)`; mapper subset
  `OK (12 tests, 96 assertions)`.
- Committed `sprint-22:` (19ad77203) on `feature/783-refactor-mappers` and
  opened PR [#1464](https://github.com/tainacan/tainacan/pull/1464).

### Prior work discovered on `feature/783`

The remote has an orphaned `feature/783` branch (never a PR) with substantial
WIP for this issue, authored earlier and never merged:

- `Tainacan\Mappers\Wiki_Data` (a concrete WikiData mapper class, 250 lines) and
  its Vue input component (398 lines), registered in `Mappers_Handler::init()`.
- `Mapper` base gains `$description`, `$add_meta_form`, a constructor, and
  `_toArray($collection_id)` / `get_metadata($collection_id)` that fold in
  per-collection custom mappings from `exposer_mapping`.
- `Mappers_Handler::get_mapper_by_slug()` (note: `$return_mapper` is used
  uninitialized on the not-found path).
- Full admin UI: `mappers-page.vue`, `mappers-list.vue`,
  `mapper-edition-form.vue`, router/store wiring, and "remove disabled mapper
  in exposers" via `show_ui` in `REST_Exposers_Controller`.

Overlap with PR #1464 is in goal, not approach: #1464 makes definitions
first-class data (`Generic_Mapper` + array registration + a disable API), while
`feature/783` keeps mappers as classes and adds the WikiData class plus the UI.

### 2026-12-15 (backend port from feature/783)

- Ported the backend half of `feature/783` onto #1464 (`e54479f9f`):
  `Mapper::get_metadata($collection_id)` + `$description`/`$add_meta_form`, the
  `Wiki_Data` mapper, collection-level `disabled_mappers` (entity + repository +
  collection-scoped exposers route), and `Mappers_Handler::get_mapper_by_slug()`.
- Full suite green: `OK (657 tests, 6125 assertions)`; mapper subset
  `OK (16 tests, 113 assertions)`.

### 2026-12-15 (WikiData input UI)

- Ported the WikiData metadata input: the Vue component + extra-component JS
  entry, the `tainacan-metadatum-get-metadata-type-object` filter, and the
  `tainacan_wikidata_component` webpack entry (`e88783b9b`). Fixed the ported
  component's deprecated `slot`/`slot-scope` attributes and `/deep/` selectors
  for the current Vue 3 + dart-sass build. Build is green.

### Remaining — mapper admin pages (the "create/disable via interface" half)

Mapped the dependency chain; it is a breaking, multi-part slice that needs its
own pass:

- Rename `REST_Metadatum_Mappers_Controller` rest_base `metadatum-mappers` →
  `mappers` and add `/mappers/{slug}` + `/collection/{id}/mappers` routes plus
  the disable logic in `update_item`.
- Store module rewrite: replace `fetchMetadatumMappers`/`updateMetadataMapperMetadata`
  with `fetchMapper`/`fetchMappers` (+ getters/mutations) hitting the new routes.
- Router helpers (`getMappersPath`, `getCollectionMappersPath`, `getMapperEditPath`,
  `getCollectionMapperEditPath`) in `admin-utilities.js`.
- The 3 Vue pages (`mappers-page`, `mappers-list`, `mapper-edition-form`), router
  entries, and navigation links (`primary-menu`, `collection-subheader`), plus the
  `hidePrimaryMenuMappersButton` admin option.
- i18n strings (`mapper`, `mappers`, `title_repository_mappers_page`, etc.).
- `metadata-mapping-list.vue` / `metadata-page.vue` wiring for per-collection mapping.

The unrelated `ProcessesPage` and router/whitespace churn in `feature/783` is
deliberately not ported.
