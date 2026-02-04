---
layout: ../../layouts/DocsLayout.astro
title: Fabless Semiconductor MRP Spec
description: Core specification for extending Craftplan to support fabless semiconductor planning, genealogy, yield, and binning workflows
---

This document defines how Craftplan should be extended to support **fabless semiconductor MRP**, where uncertainty, yield variability, and lot disaggregation are first-class concepts.

## Core Principle

Standard MRP assumes certainty: *"I know exactly what SKU I am building."*  
Fabless MRP assumes probability: *"I estimate what share of this wafer lot will become each SKU."*

## 1) BOM Model: Convergent vs Divergent

| Feature | Standard MRP (Convergent) | Fabless Semiconductor (Divergent) |
| --- | --- | --- |
| Model | Many-to-one assembly | One wafer lot yields many die/SKUs |
| Logic | Static assembly BOM | Inverted BOM (IBOM) disaggregation |
| Co-products | Rare / treated as scrap | Native outcome of sort/final test |

### Requirements

- Support **Inverted BOM (IBOM)** where one parent wafer lot can split into multiple child inventory items.
- Support **grade-based binning** so one production order can output many SKUs (e.g., standard, high-perf, low-power).
- Preserve parent-child links from wafer lot -> die lots -> packaged units.

## 2) Inventory and Lot Genealogy

Fabless traceability must go beyond serial tracking.

### Requirements

- Implement **N-th level genealogy**: finished device -> package lot -> wafer lot -> wafer coordinates (X,Y) -> fab/ingot lot.
- Track outsourced WIP across external vendor stages:
  - Fab (wafer manufacturing)
  - Sort (wafer probe)
  - Assembly (package)
  - Final Test (performance binning)
- Maintain inventory ownership while material is physically at vendor or in transit.

## 3) Yield-Aware Planning

### Requirements

- Replace static scrap factor with **dynamic yield models** by process node, product, and stage.
- Support wafer-start planning using expected good die per wafer (EGDW).
- Support **reverse planning**:
  - Input: required finished-good quantity by grade
  - Output: required wafer starts
  - Method: apply cumulative yield across Fab -> Sort -> Assembly -> Final Test

## 4) Performance Binning and Reclassification

### Requirements

- Allow final SKU assignment after test results (post-production identification).
- Support configurable speed/quality bins with distribution assumptions and actual overrides.
- Support **inventory reclassification** (part number changes) without breaking genealogy, costing, or historical lot records.

## 5) Costing Model

### Requirements

- Support **Active Standard Costing** driven by actual yields at each vendor step.
- Allocate foundry, assembly, and test costs to good output quantities by bin/grade.
- Revalue cost per good die when yield shifts, while preserving period snapshots for reporting.

## 6) Supply Chain Routing and Lead Times

### Requirements

- Add a **multi-vendor routing model** with explicit stage-to-stage lead times.
- Distinguish inventory statuses:
  - At Vendor
  - In Transit
  - Received / Available
  - Hold / Quarantine
- Support long cycle-time planning (typically 3-6 months) with ETA/aging visibility.

## Craftplan Domain Design Guidance

Recommended domain additions (or extensions):

- `Catalog`
  - `DieProduct`, `PackageProduct`, `GradeBin`, `ProcessNode`
- `Inventory`
  - `WaferLot`, `DieLot`, `PackageLot`, `LotGenealogyLink`, `InventoryReclassification`
- `Production`
  - `WaferStartOrder`, `VendorStep`, `YieldModel`, `YieldActual`, `BinningResult`
- `Purchasing`
  - Foundry/OSAT service POs and step-level service costing

## Minimal First Milestone

1. Add wafer lot and genealogy resources.
2. Add vendor routing with At Vendor / In Transit states.
3. Add yield-aware reverse planning calculator.
4. Add final-test binning that creates multiple SKU outputs from one parent lot.
5. Add reclassification action with full audit trail.

## Acceptance Criteria

- Planner can request FG by grade and compute required wafer starts.
- One wafer lot can produce multiple child SKUs with traceable genealogy.
- Cost per good unit changes with actual yield outcomes by stage.
- Inventory can be reclassified post-test without data loss.
- WIP visibility is available across foundry and OSAT handoffs.
