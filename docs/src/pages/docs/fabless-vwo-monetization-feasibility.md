---
layout: ../../layouts/DocsLayout.astro
title: VWO & Multi-Stage Monetization Feasibility
description: Feasibility and implementation design for Virtual Work Orders and sell-at-any-stage flows in Craftplan fabless MRP
---

# Feasibility and Implementation: Virtual Work Orders + Multi-Stage Monetization

This document evaluates feasibility and defines implementation details for two advanced fabless capabilities:

1. **Virtual Work Orders (VWO)** for digital-only identity transformations
2. **Multi-Stage Monetization** for selling inventory at Fab, Sort, Assembly, or FG stages

It builds on Craftplan conventions in `AGENTS.md`, the fabless core spec, implementation details, and `ROADMAP_MRP_FABLESS.md`.

## 1) Feasibility Assessment

## Overall Feasibility: **High**

Craftplan already has key primitives required for these features:

- Ash action-centric modeling supports strict transformation rules (mass balance, auditability).
- Existing lot, batch, and cost snapshot patterns can be generalized to semiconductor lineage.
- Planner and order workflows can extend to stage-specific saleability and fulfillment routing.

## Main Gaps to Close

- Deterministic BOM assumptions must be extended to probabilistic + late-binding identity.
- Current inventory states need explicit vendor/transit/stage-aware custody.
- Sales and shipping flows need UOM-aware promotion (wafer -> die -> unit) with document attachments.

## 2) Virtual Work Order (VWO): Implementation Design

## 2.1 Concept

A VWO is a **non-physical transformation order** that changes inventory identity while preserving genealogy and cost continuity.

Primary use cases:

- Late SKU assignment from Generic WIP
- Re-binning/reclassification after probe/final test outcomes
- Programmed-vs-unprogrammed conversion at customer order time

## 2.2 Domain Additions (Ash)

Recommended resources:

- `Production.VirtualWorkOrder`
  - fields: `code`, `status`, `reason`, `effective_at`, `notes`
- `Production.VirtualWorkOrderLine`
  - fields: `direction` (`input|output|scrap`), `lot_id`, `item_id`, `quantity`, `uom`
- `Inventory.InventoryReclassification`
  - link old item/lot -> new item/lot with reason and actor
- `Inventory.LotGenealogyLink`
  - extend to include `link_type` (`split`, `merge`, `vwo_transform`, `promotion`)
- `Costing.CostAdjustment`
  - non-material per-unit and fixed setup fees for VWO value-add

## 2.3 Core Rules

- **Mass Balance Rule**: sum(input qty normalized by UOM) = sum(output qty + virtual scrap).
- **No lineage break**: every output lot from VWO must retain ancestor link to original wafer lot.
- **Cost carry-forward**: inherited lot cost + VWO non-material cost adjustments.
- **Auditability**: immutable event trail for approvals, execution, reversals.

## 2.4 Key Actions

- `create_vwo` (draft)
- `validate_vwo_balance`
- `approve_vwo`
- `execute_vwo`
- `void_vwo` (before execution only)

All business logic should live in Ash resource actions/changes/validations, not LiveView handlers.

## 3) Multi-Stage Monetization: Implementation Design

## 3.1 Concept

Inventory can be sold at multiple manufacturing stages:

- Post-Fab (raw wafers)
- Post-Sort/Probe (KGD / die bank)
- Post-Assembly (untested packages)
- Post-Test (finished goods)

## 3.2 Domain Additions (Ash)

Recommended resources/fields:

- `Inventory.Lot`
  - add `stage`, `inventory_ready?`, `sellable?`, `custody_state`
- `Orders.SalesOrderLine`
  - add `requested_stage`, `as_is_acceptance?`, `required_docs`
- `Shipping.ShippingTransformation`
  - captures UOM/presentation conversion (e.g., wafer to die for shipping/invoice)
- `Documents.LotDocumentLink`
  - bind wafer map, probe summary, certs to lot + shipment

## 3.3 Core Rules

- Sales allocation must filter by `inventory_ready?` and stage compatibility.
- Shipping transformation must preserve quantity/mass-balance with explicit conversion factors.
- Early-stage sales auto-attach required technical data (wafer map, probe summary, bin report).
- Commercial terms must capture stage risk (`as_is` or qualification requirements).

## 4) Intersection Flow: Special Orders

Reference scenario: fulfill a legacy SKU from generic die bank inventory.

1. Sales demand arrives for legacy SKU.
2. Planner allocates from `Generic_WIP` in die bank.
3. VWO transforms required quantity to legacy SKU identity.
4. Sales ships directly at agreed stage (optionally bypassing final test if contract allows).
5. Genealogy and costing remain continuous from wafer origin to invoice.

## 5) Data Model and Traceability Impact

- Extend genealogy query to traverse through `vwo_transform` and `promotion` edges.
- Lot tree must support "look-through" analysis from shipped SKU to wafer coordinates.
- Defect/recall workflows must support spatial adjacency flags using coordinate-based ancestry.

## 6) Financial Model Impact

- VWO supports non-material value-add (setup/programming fees) as inventory cost additions.
- Yield-adjusted absorption still applies; VWO never hides prior yield losses.
- Margin analysis must separate:
  - manufacturing yield variance
  - virtual transformation value-add variance
  - stage-of-sale pricing effects

## 7) Implementation Plan (Mapped to Roadmap)

## Phase A (Roadmap Phase 1-2 alignment)

- Add VWO data model, genealogy link types, and mass-balance validator.
- Add lot stage/custody flags and sellable-stage policy checks.

## Phase B (Roadmap Phase 3-4 alignment)

- Add ingestion-linked re-binning triggers and VWO execution hooks.
- Add stage-aware sales allocation and shipping transformation actions.

## Phase C (Roadmap Phase 5-6 alignment)

- Add finance reports for VWO value-add and stage-based margin mix.
- Add operational dashboards for stage inventory exposure and VWO throughput.

## 8) Risks and Mitigations

- **Risk:** UOM conversion errors across wafer/die/unit.
  - **Mitigation:** centralized conversion service + property tests for conservation.
- **Risk:** lineage gaps during reclassification.
  - **Mitigation:** required genealogy link creation in execute transaction.
- **Risk:** uncontrolled re-binning.
  - **Mitigation:** approval workflow + role-based permissions + immutable audit trail.
- **Risk:** shipping without required data packages.
  - **Mitigation:** shipment blocking rule until required docs are attached.

## 9) Acceptance Criteria

- VWO can convert generic inventory to target SKU with strict mass balance.
- Re-binning/reclassification preserves full lot genealogy and cost history.
- Sales order can allocate and ship inventory from Fab/Sort/Assembly/Test stages.
- Early-stage shipments include required technical documentation automatically.
- Margin reports isolate yield effects vs VWO/stage-of-sale effects.

## 10) Recommended First Slice (MVP)

1. VWO draft -> validate -> execute for die-bank reclassification only.
2. Enable sellable-stage for KGD (`post_sort`) and FG (`post_test`) first.
3. Add mandatory wafer-map/probe-summary attachment on KGD shipment.
4. Add one finance report: `planned_vs_actual_margin_by_stage`.

