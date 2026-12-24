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
- **Default Price-Source Audit**: `includePriceSourcesSheet: true` — Automatically grade every material and labor process with `A/B/C` confidence tags and generate a dedicated `价格数据来源说明` audit sheet (with live `SUMIF` C-grade risk ratio warning).
- **Output Location**: Write generated `.xlsx` files into `output/` (which is `.gitignore`-ignored) unless the user specifies another directory. Never embed third-party or placeholder company names in headers/drawings.

## Standard 5-Step Workflow

### 1. Multimodal Drawing & Requirement Extraction
- Always inspect PDFs and photos **visually** (`read_file`), never rely on OCR alone.
- Extract: drawing/part number, revision, customer/project name, order quantity, dimensions (especially `*` key control dimensions and tolerance tables), BOM table items, wire colors/AWG/OD, pinout/wiring table, stripping steps, sleeve/tape/label/number-tube details, and assembly notes.
- When BOM quantities say `按需` (as required), compute explicit net and cut lengths:
  - Single-core / jacketed straight wires: `cut_length = sum(drawing_segments) + end_allowance (10~15mm/end)`.
  - Twisted pairs: `net_length = straight_length * 1.08 * core_count`, plus crimping allowance for cut length.

### 2. Drawing Audit Checklist (11 High-Frequency Pitfalls)
Always check and log findings into `questions` / `待工程确认疑点清单`:
1. **Visual vs. Text Discrepancy**: Check whether a sleeve/tape note (e.g., 5mm spot bundle) actually shows full-length spiral wrapping on the drawing image.
2. **Duplicate/Template-Residue BOM Rows**: Flag redundant single wires when a composite multi-core cable already includes those cores (set suspected duplicate qty to `0` with `style: "warn"`).
3. **Mutual-Exclusion / Alternative Parts**: For `in alternativa` /二选一 items, keep the primary item active (`qty >= 1`) and set the alternative to `qty: 0` (`style: "muted"`) to prevent double counting, then show the swap in `comparisons`.
4. **Plating / Variant Mismatch**: Compare link/text part numbers against screenshots (e.g., gold-plated `GA1` vs. tin-plated `T`).
5. **Unassembled / Loose-Packed Ends**: If one end says "不焊 / 压接好不用插接 / 随线同袋供货", keep full connector/terminal material counts but charge labor only for actually processed ends.
6. **Implicit Auxiliary Materials**: Add unstated drawing requirements such as `UV胶绝缘固化` or RF solder paste as explicit `style: "uv"` rows.
7. **Micro-Terminal Applicators & Setup Loss**: Flag `1.0mm` pitch micro-terminals for applicator availability, 10%–15% setup allowance, and anti-bend packaging when shipped without housings.
8. **Over-20m / Missing Pinout / VNA Testing**: Flag wires `> 20000mm` as requiring manual pricing, note missing pinouts, and separate optional RF VNA testing costs.
9. **UL/GB Wire Standard & Structure Compliance**: Preserve the customer's exact wording in BOM specs—never invent contradictory composite phrases (e.g., never rewrite `带线被` into `UL1007 护套线`) or unilaterally overwrite the part number without engineering sign-off. Always validate and flag ambiguities with `style: "warn"`:
   - **Single-core vs. Multi-core Jacketed Ambiguity**: `UL1007 / UL1015 / UL1061 / UL1571 / UL1330` are strictly **single-core hook-up wires** (no outer jacket). When a drawing writes e.g. `UL1007 24AWG 8芯线，带线被不带屏蔽`, keep the verbatim drawing text in the BOM row, state the provisional pricing basis transparently, and present **both** engineering branches in `questions` for sign-off—Branch A: discrete single-core wires (`8× UL1007 24AWG`, noting whether the drawn trunk jacket needs a separate sleeve) vs. Branch B: a multi-core unshielded jacketed cable (`UL2464 24AWG 8C` matching the drawn outer jacket & Qty `1`).
   - **AWG Range & Form Factor**: Flag impossible combinations (`UL1007 12AWG` exceeds 16AWG ceiling → `UL1015`; `UL20251` is flat ribbon, not round Ethernet; verify non-standard codes like `2687` and `BS` bare copper vs. `TS` tinned).
   - **AWG vs. mm² & Twisted-Pair Rules**: Flag metric/AWG conflicts (e.g., `2.5mm²/1.5mm²` vs. `12AWG=3.31mm²`); require explicit T568B/A pairing for CAT5E/CAT6 Ethernet and twisted-pair confirmation for RS-485/CAN differential lines.
10. **Wire-to-Terminal Fit, Pull-Force & Sleeve Rating**: Cross-check conductor gauge against crimp/ferrule ranges (e.g., `26AWG (0.13mm²)` in `VE0508 (0.5mm²)` is too loose → flag `VE0308` or double-fold); verify drawing minimum pull-force against UL486 / IPC-A-620 (catch template copy-paste such as `26AWG ≥ 3.63Kgf`, which exceeds wire breaking strength); flag low-temp `PVC热缩管` on heavy-current power wires (recommend 125°C flame-retardant PE heat-shrink).
11. **Customer-Supplied Parts & Legacy/Superseded Set Isolation**: For parts marked `客供物料`, set `unitPrice: 0.0` (`style: "muted"`) while keeping real BOM counts and noting 1%–2% incoming attrition allowance in `questions`. When a batch includes both a superseded legacy assembly and newer split standalone drawings, set `quantity: 0`, `highlight: true`, and `excludeFromSummaryBom: true` on the legacy drawing so its unit price is still shown without double-counting into `整套汇总BOM`.

### 3. Material Price Resolution
- Check [pricing-formula.md](./references/pricing-formula.md) for pricing rules, rounding conventions, and A/B/C confidence definitions.
- Strictly follow the 3-tier lookup priority:
  1. **Tier A (Internal Baseline)**: Match exact parts/records in system DB (`material_prices`), historical cost analyses (`supabase/sql/40_seed/06_finished_harness_cost_analyses.sql`), or `参考资料/` supplier sheets.
  2. **Tier B (Public Distributor / Industrial E-commerce)**: Run targeted `search_web` lookups on LCSC (立创商城), Mouser, DigiKey, or 1688 industrial wholesale for tiered tax-included CNY prices matching order batch size.
     - **Platform guardrails**: Never use Pinduoduo consumer listings; on 1688/Taobao discard sample/deposit teaser SKUs, distinguish tax-included vs. tax-excluded quotes, account for MOQ amortization, and never bypass login walls or CAPTCHAs.
  3. **Tier C (Comparable Estimate — RFQ Required)**: When a custom/customer-specified part has no public pricing, estimate from comparable industrial parts and explicitly mark `confidence: "C"` (`需询价`) in `reviewAdvice`.
- Populate `sourceChannel`, `sourceType`, `confidence` (`"A"` / `"B"` / `"C"`), `priceRange`, `queryDate`, and `reviewAdvice` on BOM items (the generator safely infers defaults if omitted) so every number stays traceable and auditable.
- Never invent opaque totals—always fill per-unit tax-included prices so `单价 × 用量` stays transparent and editable.

### 4. Standardized Process Matching
- Match every process strictly from [labor-rates-baseline.json](./references/labor-rates-baseline.json):
  - `裁线`: `0.05` per `500mm` segment per individual wire (rounded up).
  - `电测 / 外观 / 包装人工`: pick tier from `finishingByLengthMm` (`1000 / 5000 / 10000 / 15000 / 20000`).
  - Non-standard processes (`压接端子`, `穿胶壳`, `常规点胶/灌胶`, `打UV胶`, `组装连接器`, `铆压RJ45水晶头`, `主干螺旋缠胶带`, `同轴阶梯剥线`, etc.): distinguish routine potting (`常规点胶/灌胶`, `0.20~0.40/处`) from precision UV curing (`打UV胶`, `1.00/处`), pull `defaultRate` from `extendedProcesses`, and mark unconfirmed custom rates with `status: "待确认"`.
  - **Clean Process Naming**: Always keep `laborItems[].name` as pure canonical process names (e.g., `裁线`, `焊线热缩`, `压接端子`). For multi-cable assemblies (`C01/C02/...`), put sub-cable prefixes only inside `desc` and never merge multiple steps into an opaque "全工序" lump row—this keeps the deduplicated labor audit table on `价格数据来源说明` concise and verifiable.

### 5. Build & Self-Verify Excel Workbook
1. Write a structured `spec.json` (see schema below) to a temporary scratch path (e.g., `<Artifact Directory Path>/scratch/spec.json`).
2. Run the generator and built-in `Decimal` verifier:
   ```powershell
   python .agents/skills/harness-bom-quote/scripts/build_quote_excel.py --spec <path/to/spec.json> --out output/<filename>.xlsx
   ```
3. Confirm exit code `0` and verify `VERIFY_SINGLE_OK` / `VERIFY_BATCH_OK` output, embedded media count, and exact `Decimal` totals before reporting results to the user.

## `spec.json` Quick Reference

- **Shared Optional Top Keys**: `queryDate` (e.g. `"2026-12-11"`, used in source audit labels), `includePriceSourcesSheet` (`true` by default; adds `价格数据来源说明`).
- **Recommended `bomItems` Price-Source Keys** (optional, backward-compatible with safe inference if omitted): `sourceChannel`, `sourceType`, `confidence` (`"A"` | `"B"` | `"C"` or full label), `priceRange`, `queryDate`, `reviewAdvice`.
- **Recommended `laborItems` Source Keys** (optional, backward-compatible): `confidence` (`"A"` | `"B"` | `"C"`), `sourceType`, `rateBasis`, `reviewAdvice`.
- **Single Drawing (`"mode": "single"`)**: generates 4 sheets by default (`单图BOM表`, `成本分析与报价`, `价格数据来源说明`, `原始图纸`).
  - Top keys: `mode`, `pricingMode` (`"ai_estimate"` | `"blank_for_procurement"`), `embedImages` (`true`), `includePriceSourcesSheet` (`true`), `queryDate`, `title`, `quoteTitle`, `params` (`quantity`, `materialLossRate`, `processingLossRate`, `marginRate`, `freightRate`, `extraFee`), `metadata` (`[{label, value}]`), `bomItems`, `subTables` (`[{title, colSpans, headers, rows}]`, `sum(colSpans) == 13`), `techRequirements`, `laborItems`, `comparisons`, `questions`, `sources` (`[{title, path, page, dpi}]`).
- **Multi-Drawing / Multi-Spec Batch (`"mode": "batch"`)**: generates 7 sheets by default (`整套报价汇总`, `整套汇总BOM`, `单图明细BOM`, `单图工艺明细`, `待工程确认疑点清单`, `价格数据来源说明`, `原始图纸汇总`).
  - Top keys: `mode`, `pricingMode`, `embedImages`, `includePriceSourcesSheet` (`true`), `queryDate`, `title`, `subtitle`, `quantityLabel`, `batchSummaryIsSet` (`true` for 1 set of N drawings; `false` when each entry has independent `quantity`), `params`, `drawings` (`[{partNo, name, summary, quantity, note, highlight, bomItems, laborItems}]`), `batchComparisons`, `questions`, `sources`.
