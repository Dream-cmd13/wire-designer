---
name: harness-bom-quote
description: >-
  Multimodal wire-harness drawing breakdown, process matching, and quotation Excel
  generation workflow. Use when the user supplies wire-harness PDFs, engineering
  photos, inquiry screenshots, supplier URLs, or text specifications and asks to
  extract a BOM, match manufacturing processes, estimate costs/quotations, or
  generate a standardized BOM/quotation Excel workbook.
---

# Wire Harness BOM Breakdown & AI Quotation

This skill standardizes the end-to-end workflow from wire-harness drawings/photos/inquiries to a formula-linked, self-verified Excel workbook containing BOM, labor routing, cost analysis, engineering review items, and embedded original drawings.

## Default Strategy

- **Default Pricing Mode**: `ai_estimate` — Look up missing material prices via `search_web` or market/historical tiers, fill realistic tax-included estimates (highlighted in light blue for buyer verification), and provide sensitivity/alternative comparisons. Switch to `blank_for_procurement` only if the user explicitly requests "BOM only", "no pricing", or "leave unit prices blank for procurement".
- **Default Drawing Embedding**: `embedImages: true` — Automatically embed source PDFs (rendered at 180 DPI) or EXIF-corrected photos into a dedicated sheet (`原始图纸` / `原始图纸汇总`). Disable only if the user asks to omit drawings.
- **Output Location**: Write generated `.xlsx` files into `output/` (which is `.gitignore`-ignored) unless the user specifies another directory. Never embed third-party or placeholder company names in headers/drawings.

## Standard 5-Step Workflow

### 1. Multimodal Drawing & Requirement Extraction
- Always inspect PDFs and photos **visually** (`read_file`), never rely on OCR alone.
- Extract: drawing/part number, revision, customer/project name, order quantity, dimensions (especially `*` key control dimensions and tolerance tables), BOM table items, wire colors/AWG/OD, pinout/wiring table, stripping steps, sleeve/tape/label/number-tube details, and assembly notes.
- When BOM quantities say `按需` (as required), compute explicit net and cut lengths:
  - Single-core / jacketed straight wires: `cut_length = sum(drawing_segments) + end_allowance (10~15mm/end)`.
  - Twisted pairs: `net_length = straight_length * 1.08 * core_count`, plus crimping allowance for cut length.

### 2. Drawing Audit Checklist (8 High-Frequency Pitfalls)
Always check and log findings into `questions` / `待工程确认疑点清单`:
1. **Visual vs. Text Discrepancy**: Check whether a sleeve/tape note (e.g., 5mm spot bundle) actually shows full-length spiral wrapping on the drawing image.
2. **Duplicate/Template-Residue BOM Rows**: Flag redundant single wires when a composite multi-core cable already includes those cores (set suspected duplicate qty to `0` with `style: "warn"`).
3. **Mutual-Exclusion / Alternative Parts**: For `in alternativa` /二选一 items, keep the primary item active (`qty >= 1`) and set the alternative to `qty: 0` (`style: "muted"`) to prevent double counting, then show the swap in `comparisons`.
4. **Plating / Variant Mismatch**: Compare link/text part numbers against screenshots (e.g., gold-plated `GA1` vs. tin-plated `T`).
5. **Unassembled / Loose-Packed Ends**: If one end says "不焊 / 压接好不用插接 / 随线同袋供货", keep full connector/terminal material counts but charge labor only for actually processed ends.
6. **Implicit Auxiliary Materials**: Add unstated drawing requirements such as `UV胶绝缘固化` or RF solder paste as explicit `style: "uv"` rows.
7. **Micro-Terminal Applicators & Setup Loss**: Flag `1.0mm` pitch micro-terminals for applicator availability, 10%–15% setup allowance, and anti-bend packaging when shipped without housings.
8. **Over-5m / Missing Pinout / VNA Testing**: Flag wires `> 5000mm` as requiring manual pricing, note missing pinouts, and separate optional RF VNA testing costs.

### 3. Material Price Resolution
- Check [pricing-formula.md](./references/pricing-formula.md) for pricing rules and rounding conventions.
- Prefer verified system database prices (`material_prices` / `06_finished_harness_cost_analyses.sql`) when an exact part matches; otherwise run targeted `search_web` lookups for wholesale/tiered tax-included market prices (CNY) matching the order batch size.
- Never invent opaque totals—always fill per-unit tax-included prices so `单价 × 用量` stays transparent and editable.

### 4. Standardized Process Matching
- Match every process strictly from [labor-rates-baseline.json](./references/labor-rates-baseline.json):
  - `裁线`: `0.05` per `500mm` segment per individual wire (rounded up).
  - `电测 / 外观 / 包装人工`: pick tier from `finishingByLengthMm` (`500 / 1000 / 2000 / 3000 / 5000`).
  - Non-standard processes (`压接端子`, `穿胶壳`, `打UV胶`, `主干螺旋缠胶带`, `同轴阶梯剥线`, etc.): pull `defaultRate` from `extendedProcesses` and mark unconfirmed custom rates with `status: "待确认"`.

### 5. Build & Self-Verify Excel Workbook
1. Write a structured `spec.json` (see schema below) to a temporary scratch path (e.g., `<Artifact Directory Path>/scratch/spec.json`).
2. Run the generator and built-in `Decimal` verifier:
   ```powershell
   python .agents/skills/harness-bom-quote/scripts/build_quote_excel.py --spec <path/to/spec.json> --out output/<filename>.xlsx
   ```
3. Confirm exit code `0` and verify `VERIFY_SINGLE_OK` / `VERIFY_BATCH_OK` output, embedded media count, and exact `Decimal` totals before reporting results to the user.

## `spec.json` Quick Reference

- **Single Drawing (`"mode": "single"`)**: generates 3 sheets (`单图BOM表`, `成本分析与报价`, `原始图纸`).
  - Top keys: `mode`, `pricingMode` (`"ai_estimate"` | `"blank_for_procurement"`), `embedImages` (`true`), `title`, `quoteTitle`, `params` (`quantity`, `materialLossRate`, `processingLossRate`, `marginRate`, `freightRate`, `extraFee`), `metadata` (`[{label, value}]`), `bomItems`, `subTables` (`[{title, colSpans, headers, rows}]`, `sum(colSpans) == 13`), `techRequirements`, `laborItems`, `comparisons`, `questions`, `sources` (`[{title, path, page, dpi}]`).
- **Multi-Drawing / Multi-Spec Batch (`"mode": "batch"`)**: generates 6 sheets (`整套报价汇总`, `整套汇总BOM`, `单图明细BOM`, `单图工艺明细`, `待工程确认疑点清单`, `原始图纸汇总`).
  - Top keys: `mode`, `pricingMode`, `embedImages`, `title`, `subtitle`, `quantityLabel`, `batchSummaryIsSet` (`true` for 1 set of N drawings; `false` when each entry has independent `quantity`), `params`, `drawings` (`[{partNo, name, summary, quantity, note, highlight, bomItems, laborItems}]`), `batchComparisons`, `questions`, `sources`.
