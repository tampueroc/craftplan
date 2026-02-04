---
layout: ../../layouts/DocsLayout.astro
title: Fabless MRP Implementation Details
description: Technical implementation details for a probability-driven fabless semiconductor MRP model
---

# Technical Specification: Fabless Semiconductor MRP Core

## 1) Architectural Philosophy: Probability over Certainty

Standard MRP assumes deterministic outcomes (`Input A + Input B = Product C`).

Fabless semiconductor MRP must be modeled as a **stochastic system**:

- Inputs are known at start (wafer starts, route, process node, package plan).
- Final output quantity and grade mix are only confirmed after sort/final test.
- Planning, costing, and inventory classification must all operate with probabilities first, then actuals.

## 2) Model Logic: Inverted BOM (IBOM)

The IBOM governs one-to-many disaggregation from wafer lot to sellable SKUs.

### Required behavior

- **Divergent transformation:** one `WorkOrder` may create multiple SKU outputs.
- **Grade bin mapping:** map test bins to inventory items.
  - If `Test Bin = 1` -> `CPU_High_Performance`
  - If `Test Bin = 2` -> `CPU_Standard`
- **Reverse BOM planning (weighted explode):**
  - Given demand for a target grade, compute required total starts from historical grade probability.
  - Example: demand 100 `High_Performance` with expected 20% bin share implies 500 total good-die equivalents before stage losses.

## 3) Model Logic: Lot Genealogy and Flow

Replace single static location with state + path tracking across outsourced vendors.

### Chain of custody states

- `In-Transit`: moving between partners (Fab -> Sort -> Assembly -> Test).
- `At-Vendor (Wait)`: queued/held at partner site.
- `WIP (Active)`: currently being processed on equipment.
- `Die Bank`: known-good die held after probing before assembly.

### Lot splitting requirements

- Support partial lot splits (example: 25 wafers -> lots of 12 and 13).
- Keep parent-child pointers across every split/merge event.
- Preserve full backward traceability from any child lot to original parent lot.

## 4) Model Logic: Wafer Probing (UOM Pivot)

Sort is the critical conversion from wafer units to die units.

### Required behavior

- **Dual-UOM synchronization:** track both physical wafer count and virtual known-good-die count in parallel.
- **External map ingestion:** record yields from third-party STDF/CSV artifacts.
- The platform records measured outcomes; it does not infer/compute probe physics.
- Ingested results must update expected finished-goods projections in planning.

## 5) Model Logic: Unit-Level Identity (Mark ID Engine)

Manage transition from anonymous bulk WIP to unique serialized units.

### Required behavior

- **Late-binding serialization:** generate IDs at assembly marking, not at wafer start.
- **Deterministic Mark ID builder:**
  - Formula: `[Wafer_Lot_Origin] + [Wafer_Index] + [Coordinate_X] + [Coordinate_Y]`
- **Spatial mapping:** bind each serialized unit to wafer coordinates for adjacency analysis.
- Enable spatial containment workflows (flag neighboring units when a localized defect is found).

## 6) Financial and Costing Logic: Yield-Adjusted Standard Cost

Cost per good unit is yield-sensitive.

### Required behavior

- **Absorption logic:** good die absorb all cost, including losses from bad die.
- **Step-based accumulation:** Foundry + Sort + Assembly + Test.
- **Variance tracking:** compare planned vs actual yield and publish variance impact.
- Treat yield variance as a primary gross-margin driver in reporting.

## 7) Next Development Steps

1. **Data ingestion engine**
   - Build parsers for OSAT summary reports (CSV/STDF-derived feeds).
2. **Genealogy query engine**
   - Implement recursive lot-tree traversal from ingot/fab lot through finished units.
3. **Planning engine**
   - Implement cumulative-yield requirement calculator over Fab -> Sort -> Assembly -> Test stages.

