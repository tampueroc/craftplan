# ROADMAP: Fabless Semiconductor MRP on Craftplan

This roadmap defines how to evolve Craftplan from its current micro-manufacturing MRP baseline into a fabless semiconductor-ready MRP platform.

It is based on:

- `AGENTS.md` project architecture and development conventions
- `docs/src/pages/docs/fabless-semiconductor-mrp-spec.md`
- `docs/src/pages/docs/fabless_mrp_implementation_details.md`

## 0) Starting Point (Current Craftplan Baseline)

Craftplan already provides strong primitives that can be reused:

- Ash domain modeling and action-centric business logic
- Lot-based inventory and production batching workflows
- Planner/scheduling UX and cost snapshot patterns
- Purchasing, inventory, and order flows that can anchor outsourced routing

Key gap: current flows are mostly deterministic/convergent, while fabless requires probabilistic/divergent planning with deep genealogy.

## 1) Guiding Architecture

Core principle: **Probability over Certainty**.

- Planning must run on expected distributions (yield/bin probabilities).
- Execution must ingest actual outcomes from external vendors.
- Inventory identity and SKU classification may be resolved late (post-test).
- Costing must be yield-sensitive at each processing stage.

## 2) Phase Roadmap

## Phase 1: Foundation (Data Model + Traceability)

Goal: establish canonical semiconductor entities and genealogy backbone.

### Deliverables

- New/extended Ash resources in `lib/craftplan/`:
  - `Catalog`: `ProcessNode`, `GradeBin`, `DieProduct`, `PackageProduct`
  - `Inventory`: `WaferLot`, `DieLot`, `PackageLot`, `LotGenealogyLink`
  - `Production`: `VendorRoute`, `VendorStep`, `WaferStartOrder`
- Lot state model: `in_transit`, `at_vendor_wait`, `wip_active`, `die_bank`, `available`, `hold`
- Parent/child lot split model (with quantity/UOM conservation checks)
- Recursive genealogy read action (lot tree from origin to FG)

### Acceptance Criteria

- Any finished lot can be traced back to wafer lot and split lineage.
- Inventory can be represented at vendor and in transit distinctly.
- Lot tree query works for at least 4-stage chains (Fab -> Sort -> Assembly -> Test).

## Phase 2: Yield and Planning Engine

Goal: implement yield-aware reverse planning and IBOM logic.

### Deliverables

- IBOM mapping model:
  - Test bins -> sellable SKUs
  - One work order -> many possible output SKUs
- Yield model resources:
  - `YieldModel` (planned by stage/process/product)
  - `YieldActual` (recorded from vendor outcomes)
- Reverse planning service:
  - Input: demand by grade/SKU
  - Output: required wafer starts using cumulative stage yield
- Planner UI extension in LiveView for grade-aware requirement simulation

### Acceptance Criteria

- Planner can request grade-target demand and receive computed wafer starts.
- System supports weighted explode for target-bin demand.
- Planned-vs-actual yield is visible by stage.

## Phase 2.5: Bakery Baseline Trim (Domain Simplification for Fabless Pivot)

Goal: reduce bakery-specific surface area so fabless workflows become the default mental model, UI path, and data model focus.

### Deliverables

- Scope inventory and classify existing bakery artifacts:
  - resources/actions
  - LiveViews/routes/navigation entries
  - seeds/fixtures/factories/docs
- Define a trim strategy per artifact:
  - remove (dead or conflicting)
  - isolate (legacy namespace/feature flag)
  - retain (still generic and reusable)
- Introduce explicit bounded contexts:
  - `fabless_core` (default)
  - `legacy_bakery` (opt-in only, no default navigation)
- Planner and navigation cleanup:
  - fabless planner becomes default production entry
  - hide/de-emphasize bakery-specific screens from primary ops flow
- Seed/test alignment:
  - fabless-first demo seed path
  - migrate core tests to fabless fixtures; keep legacy tests tagged and isolated
- Data migration and compatibility plan:
  - safe deprecation of renamed/retired entities
  - transitional adapters where required to avoid breaking active environments

### Acceptance Criteria

- Primary user journey (navigation + planner + inventory views) is fabless-first with no bakery terminology required.
- Bakery-specific features are either removed or isolated behind explicit legacy boundaries.
- CI defaults run fabless suites first; legacy suites remain available under tags/profile.
- Seeded demo environment boots into a coherent fabless scenario (route, yield model, IBOM, genealogy).
- A written deprecation matrix exists for removed/renamed bakery artifacts, including migration guidance.

## Phase 3: External Data Ingestion (Sort/Test)

Goal: capture real manufacturing outcomes from foundry/OSAT data.

### Deliverables

- CSV/STDF-derived ingestion pipeline under `lib/craftplan/csv/` and production domain actions
- Probe/map ingestion:
  - wafer identity
  - die coordinates
  - test-bin assignments
  - known-good-die counts
- Idempotent import actions with audit log and file provenance
- Error handling/reporting for partial invalid files

### Acceptance Criteria

- Imported sort/test files update lot status and expected FG projections.
- Re-import of same dataset is idempotent.
- Import failures are actionable with row-level diagnostics.

## Phase 4: Binning, Reclassification, Virtual Work Orders, and Unit Identity

Goal: operationalize late SKU realization and serialized identity where needed.

### Deliverables

- Final test binning actions producing multiple child SKU lots from one parent lot
- Inventory reclassification action preserving genealogy and cost history
- Virtual Work Order (VWO) framework for digital-only identity transformation:
  - draft -> validate (mass balance) -> approve -> execute lifecycle
  - genealogy-preserving transforms from generic WIP to customer-specific SKU
  - support virtual scrap and non-material value-add costs (e.g., programming/setup fees)
- Multi-stage monetization enablement:
  - allow sales allocation from Fab, Sort/Die Bank (KGD), Assembly, and FG stages
  - enforce stage sellability policies and contract flags (e.g., `as_is` acceptance)
  - shipping transformation support for UOM/presentation conversion (wafer -> die -> unit)
- Technical documentation linking for early-stage sales:
  - auto-attach wafer map, probe summary, and required lot docs to shipment package
- Optional Mark ID engine (late-binding at assembly marking):
  - deterministic builder: `[WaferLotOrigin]+[WaferIndex]+[X]+[Y]`
  - spatial adjacency link model for containment analysis
- UI workflows for bin review, approval, and lot conversion

### Acceptance Criteria

- One parent lot can generate multiple SKU lots with full traceability.
- Post-test reclassification does not break cost or history.
- VWO can convert generic WIP to target SKU with strict input-output mass balance.
- Sales orders can allocate and ship inventory from approved intermediate stages.
- Early-stage shipments automatically include required technical data attachments.
- Serialized path works for selected products without forcing all products.

## Phase 5: Yield-Adjusted Costing and Finance

Goal: align economics with stochastic yield outcomes.

### Deliverables

- Step-based costing accumulation (Fab + Sort + Assembly + Test)
- Yield-adjusted absorption model (bad die cost absorbed into good output)
- Planned vs actual yield variance report and margin impact view
- Cost snapshots at stage and finished-good level

### Acceptance Criteria

- Unit cost automatically changes with yield outcomes.
- Variance report isolates yield-driven margin changes.
- Historical runs remain immutable for period reporting.

## Phase 6: Production Hardening and UX

Goal: make the system production-ready for fabless operations.

### Deliverables

- Role-based controls for route steps, reclassification, and import approvals
- Role-based controls for VWO approvals/execution and stage-based shipment releases
- Planner dashboards for:
  - WIP by vendor/state
  - transit aging/ETA risk
  - yield trend by node/package/vendor
- Operational dashboards for:
  - inventory exposure by monetization stage (Fab/Sort/Assembly/FG)
  - VWO throughput, queue aging, and exception rates
- Performance tuning for large lot trees and high-volume test imports
- Operational playbooks and docs updates

### Acceptance Criteria

- Core workflows are test-covered and operable end-to-end.
- Dashboards support weekly fabless ops cadence.
- Query and import performance are acceptable at pilot scale.

## 3) Cross-Cutting Implementation Rules (from Craftplan conventions)

- Keep business rules in `Ash.Resource` actions/validations, not LiveViews.
- Use explicit read/update actions for UI flows; avoid ad-hoc data access.
- Use `Ash.Query.load/2` / `Ash.load/3` for preloads before rendering.
- Keep migrations and `priv/resource_snapshots/` in lockstep.
- Prefer reusable components in `lib/craftplan_web/components/`.

## 4) Testing Strategy by Phase

- Domain tests (`test/craftplan/`): genealogy, split/merge invariants, yield math, costing.
- LiveView tests (`test/craftplan_web/`): planner screens, binning/reclass forms, import UX.
- Import tests: idempotency, malformed files, partial acceptance.
- Regression packs: deterministic fixtures for planned vs actual variance snapshots.

## 5) Suggested Milestone Sequence

1. Phase 1 + minimal lot-tree query
2. Phase 2 reverse planning MVP
3. Phase 2.5 bakery trim + fabless-first defaults
4. Phase 3 CSV ingestion MVP (STDF bridge later)
5. Phase 4 binning/reclassification
6. Phase 5 costing and finance reports
7. Phase 6 hardening and pilot rollout

## 6) Definition of Done (Program Level)

Craftplan can be considered fabless-MRP capable when:

- Demand by grade can be translated into wafer starts using cumulative yield.
- External sort/test outcomes drive lot conversion and SKU realization.
- Full lot genealogy is preserved across splits, vendors, and reclassification.
- Yield-adjusted costing and variance reporting are available for finance.
- Operations can track inventory state across outsourced routes end-to-end.
- Virtual Work Orders can transform inventory identity without breaking genealogy or cost continuity.
- Intermediate-stage inventory can be sold and shipped with required technical documentation.
