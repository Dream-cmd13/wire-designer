#!/usr/bin/env python3
"""Universal Excel generator and Decimal self-verifier for harness BOM & quotation."""

from __future__ import annotations

import argparse
import io
import json
import math
import os
import sys
import tempfile
import zipfile
import re
from pathlib import Path
from decimal import Decimal, ROUND_HALF_UP
from typing import Any

import fitz
import openpyxl
from openpyxl.drawing.image import Image as XLImage
from openpyxl.styles import Alignment, Border, Font, PatternFill, Side
from openpyxl.utils import get_column_letter
from PIL import Image, ImageOps

FONT_FAMILY = "微软雅黑"

font_title = Font(name=FONT_FAMILY, size=14, bold=True, color="FFFFFF")
font_section = Font(name=FONT_FAMILY, size=10, bold=True, color="1F4E78")
font_header = Font(name=FONT_FAMILY, size=10, bold=True, color="FFFFFF")
font_label = Font(name=FONT_FAMILY, size=9, bold=True, color="1F4E78")
font_body = Font(name=FONT_FAMILY, size=10, bold=False, color="1A1A1A")
font_body_bold = Font(name=FONT_FAMILY, size=10, bold=True, color="1A1A1A")
font_muted = Font(name=FONT_FAMILY, size=10, italic=True, color="666666")
font_warn = Font(name=FONT_FAMILY, size=10, bold=True, color="7F4F00")
font_uv = Font(name=FONT_FAMILY, size=10, bold=False, color="0F3D5E")
font_uv_bold = Font(name=FONT_FAMILY, size=10, bold=True, color="0F3D5E")
font_conf_a = Font(name=FONT_FAMILY, size=10, bold=True, color="137333")
font_note = Font(name=FONT_FAMILY, size=9, italic=True, color="4A5568")
font_total = Font(name=FONT_FAMILY, size=11, bold=True, color="1F4E78")

fill_title = PatternFill("solid", fgColor="1F4E78")
fill_section = PatternFill("solid", fgColor="DCE6F1")
fill_label = PatternFill("solid", fgColor="EDF2F8")
fill_header = PatternFill("solid", fgColor="1F4E78")
fill_white = PatternFill("solid", fgColor="FFFFFF")
fill_zebra = PatternFill("solid", fgColor="F5F7FA")
fill_muted = PatternFill("solid", fgColor="F2F2F2")
fill_warn = PatternFill("solid", fgColor="FFF3CD")
fill_uv = PatternFill("solid", fgColor="E8F4FD")
fill_conf_a = PatternFill("solid", fgColor="E6F4EA")
fill_input = PatternFill("solid", fgColor="FAFDF7")
fill_highlight = PatternFill("solid", fgColor="D9E8FB")

thin_side = Side(border_style="thin", color="D9D9D9")
med_bottom = Side(border_style="medium", color="1F4E78")
border_cell = Border(left=thin_side, right=thin_side, top=thin_side, bottom=thin_side)
border_header = Border(left=thin_side, right=thin_side, top=thin_side, bottom=med_bottom)

align_center = Alignment(horizontal="center", vertical="center", wrap_text=True)
align_left = Alignment(horizontal="left", vertical="center", wrap_text=True)
align_right = Alignment(horizontal="right", vertical="center", wrap_text=True)


def style_range(
    ws: openpyxl.worksheet.worksheet.Worksheet,
    min_col: int,
    min_row: int,
    max_col: int,
    max_row: int,
    font: Font | None = None,
    fill: PatternFill | None = None,
    alignment: Alignment | None = None,
    border: Border | None = border_cell,
) -> None:
    """Apply consistent formatting across a rectangular cell range."""
    for r in range(min_row, max_row + 1):
        for c in range(min_col, max_col + 1):
            cell = ws.cell(row=r, column=c)
            if font is not None:
                cell.font = font
            if fill is not None:
                cell.fill = fill
            if alignment is not None:
                cell.alignment = alignment
            if border is not None:
                cell.border = border


def estimate_height(cells_and_spans: list[tuple[Any, float]], min_height: int = 22, line_height: int = 15) -> int:
    """Estimate safe row height for wrapped Chinese/ASCII text."""
    max_lines = 1
    for text, span_w in cells_and_spans:
        if text is None:
            continue
        s = str(text)
        if not s or s.startswith("="):
            continue
        eff_w = max(span_w - 2, 6)
        lines = 0
        for part in s.split("\n"):
            visual_len = sum(1.85 if ord(ch) > 127 else 1.0 for ch in part)
            lines += max(1, int((visual_len + eff_w - 1) // eff_w))
        max_lines = max(max_lines, lines)
    return max(min_height, max_lines * line_height + 8)


def setup_print(ws: openpyxl.worksheet.worksheet.Worksheet, landscape: bool = True, fit_height: int = 0) -> None:
    """Configure A4 fit-to-page print settings."""
    ws.page_setup.orientation = ws.ORIENTATION_LANDSCAPE if landscape else ws.ORIENTATION_PORTRAIT
    ws.page_setup.paperSize = ws.PAPERSIZE_A4
    ws.sheet_properties.pageSetUpPr.fitToPage = True
    ws.page_setup.fitToWidth = 1
    ws.page_setup.fitToHeight = fit_height


def to_dec(val: Any, default: str = "0") -> Decimal:
    """Convert numeric or string values safely into Decimal."""
    if val is None or val == "":
        return Decimal(default)
    return Decimal(str(val))


def round2(val: Decimal) -> Decimal:
    """Round Decimal half-up to 2 decimal places."""
    return val.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)


def prepare_source_png(src: dict[str, Any], tmp_dir: str, idx: int) -> tuple[str, int, int]:
    """Render a PDF page or normalize an image with EXIF orientation into PNG."""
    src_path = src["path"]
    if not os.path.exists(src_path):
        raise FileNotFoundError(f"Source drawing file not found: {src_path}")

    out_png = os.path.join(tmp_dir, f"drawing_{idx}.png")
    ext = os.path.splitext(src_path)[1].lower()
    if ext == ".pdf":
        dpi = int(src.get("dpi", 180))
        page_idx = int(src.get("page", 0))
        doc = fitz.open(src_path)
        try:
            pix = doc[page_idx].get_pixmap(dpi=dpi, alpha=False)
            pix.save(out_png)
            return out_png, pix.width, pix.height
        finally:
            doc.close()

    with Image.open(src_path) as im:
        im_fixed = ImageOps.exif_transpose(im)
        if im_fixed.mode not in ("RGB", "RGBA"):
            im_fixed = im_fixed.convert("RGB")
        w, h = im_fixed.size
        im_fixed.save(out_png, format="PNG")
        return out_png, w, h


def build_images_sheet(
    wb: openpyxl.Workbook,
    sheet_name: str,
    title: str,
    sources: list[dict[str, Any]],
    tmp_dir: str,
    *, compress: bool = False,
) -> int:
    """Create the embedded original drawings sheet and return embedded image count."""
    ws = wb.create_sheet(sheet_name)
    ws.views.sheetView[0].showGridLines = False

    max_col = 13
    ws.merge_cells(start_row=1, start_column=1, end_row=1, end_column=max_col)
    ws.cell(row=1, column=1, value=title)
    style_range(ws, 1, 1, max_col, 1, font=font_title, fill=fill_title, alignment=align_center)
    ws.row_dimensions[1].height = 30

    ws.merge_cells(start_row=2, start_column=1, end_row=2, end_column=max_col)
    ws.cell(row=2, column=1, value=f"说明：已嵌入全部 {len(sources)} 页图纸。" + ("超过 8 页，使用 JPEG 压缩。" if compress else ""))
    style_range(ws, 1, 2, max_col, 2, font=font_label, fill=fill_label, alignment=align_left)
    ws.row_dimensions[2].height = 24
    ws.row_dimensions[3].height = 8

    for c_idx in range(1, max_col + 1):
        ws.column_dimensions[get_column_letter(c_idx)].width = 11

    cur_row = 4
    is_portrait_only = False
    for idx, src in enumerate(sources, 1):
        png_path, iw, ih = prepare_source_png(src, tmp_dir, idx)
        if len(sources) == 1 and ih > iw:
            is_portrait_only = True

        ws.merge_cells(start_row=cur_row, start_column=1, end_row=cur_row, end_column=max_col)
        src_title = src.get("title") or os.path.basename(src["path"])
        ws.cell(row=cur_row, column=1, value=f"图 {idx}/{len(sources)}：{src_title}（原始像素 {iw}×{ih}）")
        style_range(ws, 1, cur_row, max_col, cur_row, font=font_header, fill=fill_header, alignment=align_left)
        ws.row_dimensions[cur_row].height = 24

        if ih > iw:
            disp_h = int(src.get("displayHeight", 960))
            disp_w = round(disp_h * iw / ih)
        else:
            disp_w = int(src.get("displayWidth", 1040 if len(sources) == 1 else 960))
            disp_h = round(disp_w * ih / iw)

        embedded_path = png_path
        if compress:
            embedded_path = os.path.join(tmp_dir, f'drawing_{idx}.jpg')
            with Image.open(png_path) as page:
                page.thumbnail((2000, 2000), Image.Resampling.LANCZOS)
                page.convert('RGB').save(embedded_path, 'JPEG', quality=82)
        xl_img = XLImage(embedded_path)
        xl_img.width = disp_w
        xl_img.height = disp_h
        ws.add_image(xl_img, f"A{cur_row + 1}")

        # 18pt row height = 24px at 96 DPI; leave 2 spacer rows below each image
        img_rows = math.ceil(disp_h / 24)
        for rr in range(cur_row + 1, cur_row + 1 + img_rows + 2):
            ws.row_dimensions[rr].height = 18

        cur_row += 1 + img_rows + 2

    setup_print(ws, landscape=not is_portrait_only, fit_height=1 if len(sources) == 1 else 0)
    return len(ws._images)


def row_style_for_tag(tag: str, zebra_idx: int) -> tuple[PatternFill, Font]:
    """Map semantic style tag to fill and font."""
    if tag == "warn":
        return fill_warn, font_warn
    if tag == "uv":
        return fill_uv, font_uv
    if tag == "muted":
        return fill_muted, font_muted
    return (fill_white if zebra_idx % 2 == 0 else fill_zebra), font_body


def normalize_confidence(raw: Any, default_level: str = "C", for_labor: bool = False) -> tuple[str, str]:
    """Normalize confidence grade letter ('A'/'B'/'C') and canonical display label."""
    s = str(raw or "").strip()
    upper = s.upper()
    if upper.startswith("A") or "A级" in s:
        label = s if ("A级" in s or "-" in s) else ("A级-系统定价引擎" if for_labor else "A级-内部历史库")
        return "A", label
    if upper.startswith("B") or "B级" in s:
        label = s if ("B级" in s or "-" in s) else "B级-公开平台行情"
        return "B", label
    if upper.startswith("C") or "C级" in s:
        label = s if ("C级" in s or "-" in s) else ("C级-非标估算(待核定)" if for_labor else "C级-同类估算(需询价)")
        return "C", label

    if default_level == "A":
        return "A", "A级-系统定价引擎" if for_labor else "A级-内部历史库"
    if default_level == "B":
        return "B", "B级-公开平台行情"
    return "C", "C级-非标估算(待核定)" if for_labor else "C级-同类估算(需询价)"


def confidence_style(grade_or_label: str) -> tuple[PatternFill, Font]:
    """Return fill and bold/colored font corresponding to A/B/C confidence tier."""
    s = str(grade_or_label or "").upper()
    if s.startswith("A"):
        return fill_conf_a, font_conf_a
    if s.startswith("B"):
        return fill_uv, font_uv_bold
    return fill_warn, font_warn


def infer_material_source_fields(
    item: dict[str, Any],
    pricing_mode: str,
    default_query_date: str,
) -> dict[str, str]:
    """Infer structured price-source fields when optional keys are omitted from spec.json."""
    tag = item.get("style", "normal")
    raw_channel = str(item.get("sourceChannel", "")).strip()
    raw_note = str(item.get("priceNote") or item.get("note", "")).strip()
    raw_range = str(item.get("priceRange", "")).strip()
    raw_type = str(item.get("sourceType", "")).strip()
    raw_advice = str(item.get("reviewAdvice", "")).strip()
    q_date = str(item.get("queryDate") or default_query_date or "").strip()

    combined = f"{raw_channel} {raw_note} {raw_range} {item.get('sourceTag', '')}"
    combined_lower = combined.lower()

    if pricing_mode != "ai_estimate" and item.get("unitPrice") is None:
        default_grade = "C"
        default_channel = raw_channel or "待采购询价填入"
        default_type = raw_type or "待采购填价"
        default_advice = raw_advice or "由采购填入正式含税单价后自动重算"
    elif any(k in combined_lower for k in ("material_prices", "06_finished_harness", "历史", "参考资料", "系统库", "server/")):
        default_grade = "A"
        default_channel = raw_channel or "系统内部历史库 / 实单报价"
        default_type = raw_type or "系统内部历史库"
        default_advice = raw_advice or "已对齐系统历史基线，按当前批量复核即可"
    elif any(k in combined_lower for k in ("mouser", "digikey", "lcsc", "立创", "贸泽", "1688", "淘宝", "京东", "官网", "分销", "电商")):
        default_grade = "B"
        default_channel = raw_channel or "公开电商 / 授权分销平台"
        default_type = raw_type or "公开平台行情"
        default_advice = raw_advice or "核实含税及起订量 MOQ 阶梯价"
    elif tag == "uv":
        default_grade = "B"
        default_channel = raw_channel or "行业辅材耗材折算"
        default_type = raw_type or "行业耗材折算"
        default_advice = raw_advice or "确认胶水/辅材实际单耗或是否并入工费"
    else:
        default_grade = "C"
        default_channel = raw_channel or "同类规格比价估算"
        default_type = raw_type or "同类比价估算"
        default_advice = raw_advice or "高优先级：向原厂/代理询含税单价与 MOQ"

    grade, conf_label = normalize_confidence(item.get("confidence"), default_level=default_grade, for_labor=False)
    if not raw_type:
        if grade == "A":
            raw_type = "系统内部历史库"
        elif grade == "B":
            raw_type = "公开平台行情"
        else:
            raw_type = "同类比价估算"

    basis = raw_range or raw_note or "按同规格批量含税市场价/内部基准核算"
    if q_date and q_date not in basis and grade == "B":
        basis = f"{q_date} 查询：{basis}"

    return {
        "channel": raw_channel or default_channel,
        "sourceType": raw_type,
        "grade": grade,
        "confidenceLabel": conf_label,
        "priceRange": basis,
        "queryDate": q_date,
        "sourceUrl": str(item.get("sourceUrl") or ""),
        "reviewAdvice": raw_advice or default_advice,
    }


def infer_labor_source_fields(op: dict[str, Any]) -> dict[str, str]:
    """Infer structured labor-rate source fields when optional keys are omitted."""
    raw_src = str(op.get("source", "")).strip()
    raw_status = str(op.get("status", "")).strip()
    raw_type = str(op.get("sourceType", "")).strip()
    raw_basis = str(op.get("rateBasis", "")).strip()
    raw_advice = str(op.get("reviewAdvice", "")).strip()
    combined = f"{raw_src} {raw_status} {op.get('desc', '')}".lower()

    if raw_status == "待确认" or "非标" in combined or "估算" in combined:
        default_grade = "C"
        default_type = raw_type or "AI 非标估算"
        default_advice = raw_advice or "需车间工艺核定实际工时与工价"
    elif "server/pricing" in combined or "引擎" in combined or "标准规则" in combined or "pricing.ts" in combined:
        default_grade = "A"
        default_type = raw_type or "系统标准规则"
        default_advice = raw_advice or "口径已对齐系统定价引擎，按实际难点微调"
    elif "06_finished" in combined or "历史" in combined or "基线" in combined or "baseline" in combined:
        default_grade = "A"
        default_type = raw_type or "系统内部历史库"
        default_advice = raw_advice or "已对齐历史成品成本库，可按车间机台效率复核"
    else:
        default_grade = "B"
        default_type = raw_type or "行业通用工艺"
        default_advice = raw_advice or "与车间确认工时口径"

    grade, conf_label = normalize_confidence(op.get("confidence"), default_level=default_grade, for_labor=True)
    return {
        "origin": raw_src or ("server/pricing.ts / 历史成本库" if grade == "A" else "AI 工艺经验估算"),
        "sourceType": raw_type or default_type,
        "grade": grade,
        "confidenceLabel": conf_label,
        "rateBasis": raw_basis or op.get("desc", "") or "按标准工艺费率口径核算",
        "reviewAdvice": raw_advice or default_advice,
    }


def append_critique_ledger(ws, row, widths, findings):
    ws.merge_cells(start_row=row, start_column=1, end_row=row, end_column=9)
    title = '工程规则' if all(f.get('origin') == 'rule' for f in findings) else 'AI 反方挑刺与工程复核'
    ws.cell(row, 1, f'四、{title}台账（共 {len(findings)} 项）')
    style_range(ws, 1, row, 9, row, font=font_section, fill=fill_section, alignment=align_left)
    ws.row_dimensions[row].height = 22
    columns = ((1, 1), (2, 2), (3, 3), (4, 5), (6, 7), (8, 8), (9, 9))
    labels = ('序号', '严重度', '类别', '涉及对象', '问题', '依据', '修正建议')
    severity = {'blocker': ('阻断', fill_warn), 'warning': ('警告', fill_uv), 'info': ('提示', fill_conf_a)}
    targets = {'drawing': '图纸', 'material': '物料', 'price': '物料核价', 'labor': '工序'}

    def write_row(values, number, header=False, severity_fill=None):
        for index, ((start, end), value) in enumerate(zip(columns, values)):
            if end > start:
                ws.merge_cells(start_row=number, start_column=start, end_row=number, end_column=end)
            ws.cell(number, start, value)
            fill = fill_header if header else severity_fill if index == 1 else fill_white
            style_range(ws, start, number, end, number, font=font_header if header else font_body,
                        fill=fill, alignment=align_left, border=border_cell)
        ws.row_dimensions[number].height = estimate_height(
            [(str(value), sum(widths[start - 1:end])) for (start, end), value in zip(columns, values)],
            min_height=24,
        )

    write_row(labels, row + 1, header=True)
    for index, finding in enumerate(findings, 1):
        label, fill = severity.get(finding.get('severity'), ('提示', fill_conf_a))
        target = targets.get(finding.get('targetType'), '其他')
        if finding.get('targetIndex') is not None:
            target += f" #{finding['targetIndex'] + 1}"
        source = '规则提示' if finding.get('origin') == 'rule' else '反方复核'
        write_row((index, label, source + ' · ' + finding.get('category', ''), target, finding.get('issue', ''),
                   finding.get('evidence', ''), finding.get('suggestion', '')), row + 1 + index, severity_fill=fill)


def build_price_sources_sheet(
    wb: openpyxl.Workbook,
    title: str,
    material_entries: list[dict[str, Any]],
    labor_entries: list[dict[str, Any]],
    params: dict[str, Any],
    cost_sheet_name: str,
    mat_start_r: int,
    mat_end_r: int,
    conf_col: str,
    cost_col: str,
    total_mat_cell: str,
    pricing_mode: str,
    audit_findings: list[dict[str, Any]] | None = None,
) -> dict[str, Any]:
    """Build the standardized '价格数据来源说明' audit ledger sheet."""
    ws = wb.create_sheet("价格数据来源说明")
    widths = [6, 36, 13, 8, 16, 20, 36, 42, 34]

    ws.merge_cells("A1:I1")
    ws["A1"] = f"{title} — 价格与工艺费率数据来源及置信度审计台账"
    style_range(ws, 1, 1, 9, 1, font=font_title, fill=fill_title, alignment=align_center)
    ws.row_dimensions[1].height = 30

    ws.merge_cells("A2:I2")
    ws["A2"] = (
        "说明：本页签记录 BOM 材料单价、加工工价与财务参数的出处、行情区间及置信度等级；"
        "A级(浅绿)=系统内部库/定价引擎，B级(浅蓝)=立创/Mouser/DigiKey/1688 公开平台行情，C级(琥珀黄)=同类比价/非标估算（需采购/车间优先核价）。"
    )
    style_range(ws, 1, 2, 9, 2, font=font_label, fill=fill_label, alignment=align_left)
    ws.row_dimensions[2].height = 28
    ws.row_dimensions[3].height = 8

    # Block 1: Material Unit Price Sources
    ws.merge_cells("A4:I4")
    ws["A4"] = f"一、物料含税单价数据来源台账（共 {len(material_entries)} 类物料）"
    style_range(ws, 1, 4, 9, 4, font=font_section, fill=fill_section, alignment=align_left)
    ws.row_dimensions[4].height = 22

    mat_hdrs = [
        "序号", "物料规格型号", "采用含税单价(元)", "单位", "来源类型",
        "置信度等级", "具体来源平台 / 系统表 / 参考文件", "市场/历史参考区间与换算说明", "采购复核建议",
    ]
    for idx, text in enumerate(mat_hdrs, 1):
        c = ws.cell(row=5, column=idx, value=text)
        c.font = font_header
        c.fill = fill_header
        c.alignment = align_center
        c.border = border_header
    ws.row_dimensions[5].height = 26

    a_cnt = b_cnt = c_cnt = 0
    cur_r = 6
    if material_entries:
        for idx, m in enumerate(material_entries):
            r = cur_r
            rf = fill_white if idx % 2 == 0 else fill_zebra
            grade = m["grade"]
            if grade == "A":
                a_cnt += 1
            elif grade == "B":
                b_cnt += 1
            else:
                c_cnt += 1
            up = m["unitPrice"] if (pricing_mode == "ai_estimate" or m["unitPrice"] is not None) else None
            vals = [
                idx + 1,
                m["spec"],
                up if up is not None else "待填",
                m["unit"],
                m["sourceType"],
                m["confidenceLabel"],
                '\n'.join(filter(None, (m['channel'], m.get('sourceUrl')))),
                m["priceRange"],
                m["reviewAdvice"],
            ]
            for c_idx, val in enumerate(vals, 1):
                c = ws.cell(row=r, column=c_idx, value=val)
                c.border = border_cell
                if c_idx == 6:
                    cf, cfont = confidence_style(m["confidenceLabel"])
                    c.fill, c.font = cf, cfont
                else:
                    c.fill = rf
                    c.font = font_body_bold if c_idx in (2, 3) else font_body
                if c_idx in (1, 4, 5, 6):
                    c.alignment = align_center
                elif c_idx == 3:
                    c.alignment = align_right if isinstance(val, (int, float)) else align_center
                    if isinstance(val, (int, float)):
                        c.number_format = "0.0000" if float(val) < 0.1 and float(val) != 0 else "0.00"
                else:
                    c.alignment = align_left
            ws.row_dimensions[r].height = estimate_height(
                [(m["spec"], widths[1]), (vals[6], widths[6]), (m["priceRange"], widths[7]), (m["reviewAdvice"], widths[8])],
                min_height=24,
            )
            cur_r += 1
    else:
        ws.merge_cells(start_row=cur_r, start_column=1, end_row=cur_r, end_column=9)
        ws.cell(row=cur_r, column=1, value="（暂无物料条目）")
        style_range(ws, 1, cur_r, 9, cur_r, font=font_muted, fill=fill_white, alignment=align_center)
        ws.row_dimensions[cur_r].height = 22
        cur_r += 1

    # C-grade risk summary row with live SUMIF formula
    sum_row = cur_r
    ws.merge_cells(start_row=sum_row, start_column=1, end_row=sum_row, end_column=9)
    if material_entries and mat_end_r >= mat_start_r:
        c_sum_expr = f"SUMIF({cost_sheet_name}!${conf_col}${mat_start_r}:${conf_col}${mat_end_r}, \"C级*\", {cost_sheet_name}!${cost_col}${mat_start_r}:${cost_col}${mat_end_r})"
        tot_ref = f"{cost_sheet_name}!{total_mat_cell}"
        risk_formula = (
            f'="置信度统计与采购优先级提示：本单 {len(material_entries)} 类物料中 A级(内部库) {a_cnt} 项、B级(公开行情) {b_cnt} 项、C级(需询价) {c_cnt} 项；'
            f'C 级物料材料费合计 = "&TEXT({c_sum_expr},"0.00")&" 元（占材料费 "&TEXT(IF({tot_ref}>0,{c_sum_expr}/{tot_ref},0),"0.0%")&"），'
            + ('建议采购优先向原厂/代理询价复核。"' if c_cnt > 0 else '当前无高风险 C 级估价物料。"')
        )
    else:
        risk_formula = "置信度统计：暂无可统计物料。"
    ws.cell(row=sum_row, column=1, value=risk_formula)
    if c_cnt > 0:
        style_range(ws, 1, sum_row, 9, sum_row, font=font_warn, fill=fill_warn, alignment=align_left)
    else:
        style_range(ws, 1, sum_row, 9, sum_row, font=font_conf_a, fill=fill_conf_a, alignment=align_left)
    ws.row_dimensions[sum_row].height = 28
    cur_r += 1

    ws.row_dimensions[cur_r].height = 8
    cur_r += 1

    # Block 2: Deduplicated Labor Process Rate Sources
    unique_labor: list[dict[str, Any]] = []
    seen_labor: set[tuple[str, str, str]] = set()
    for op in labor_entries:
        rate_str = f"{float(op.get('rate', 0)):.4f}"
        key = (str(op.get("name", "")).strip(), rate_str, str(op.get("unit", "点")).strip())
        if key in seen_labor:
            continue
        seen_labor.add(key)
        linfo = infer_labor_source_fields(op)
        unique_labor.append({
            "name": key[0],
            "rate": float(op.get("rate", 0)),
            "unit": key[2],
            **linfo,
        })

    ws.merge_cells(start_row=cur_r, start_column=1, end_row=cur_r, end_column=9)
    ws.cell(row=cur_r, column=1, value=f"二、加工工艺费率数据来源台账（去重后共 {len(unique_labor)} 类工序工价）")
    style_range(ws, 1, cur_r, 9, cur_r, font=font_section, fill=fill_section, alignment=align_left)
    ws.row_dimensions[cur_r].height = 22
    cur_r += 1

    lab_hdrs = [
        "序号", "工序类别 / 名称", "采用工价(元)", "单位", "来源类型",
        "置信度等级", "具体出处文件 / 历史方案号", "规则或历史费率区间说明", "工程 / 车间复核建议",
    ]
    for idx, text in enumerate(lab_hdrs, 1):
        c = ws.cell(row=cur_r, column=idx, value=text)
        c.font = font_header
        c.fill = fill_header
        c.alignment = align_center
        c.border = border_header
    ws.row_dimensions[cur_r].height = 26
    cur_r += 1

    if unique_labor:
        for idx, op in enumerate(unique_labor):
            r = cur_r
            rf = fill_white if idx % 2 == 0 else fill_zebra
            vals = [
                idx + 1, op["name"], op["rate"], op["unit"], op["sourceType"],
                op["confidenceLabel"], op["origin"], op["rateBasis"], op["reviewAdvice"],
            ]
            for c_idx, val in enumerate(vals, 1):
                c = ws.cell(row=r, column=c_idx, value=val)
                c.border = border_cell
                if c_idx == 6:
                    cf, cfont = confidence_style(op["confidenceLabel"])
                    c.fill, c.font = cf, cfont
                else:
                    c.fill = rf
                    c.font = font_body_bold if c_idx in (2, 3) else font_body
                if c_idx in (1, 4, 5, 6):
                    c.alignment = align_center
                elif c_idx == 3:
                    c.alignment = align_right
                    c.number_format = "0.00"
                else:
                    c.alignment = align_left
            ws.row_dimensions[r].height = estimate_height(
                [(op["name"], widths[1]), (op["origin"], widths[6]), (op["rateBasis"], widths[7]), (op["reviewAdvice"], widths[8])],
                min_height=22,
            )
            cur_r += 1
    else:
        ws.merge_cells(start_row=cur_r, start_column=1, end_row=cur_r, end_column=9)
        ws.cell(row=cur_r, column=1, value="（暂无工序条目）")
        style_range(ws, 1, cur_r, 9, cur_r, font=font_muted, fill=fill_white, alignment=align_center)
        ws.row_dimensions[cur_r].height = 22
        cur_r += 1

    ws.row_dimensions[cur_r].height = 8
    cur_r += 1

    # Block 3: Financial Pricing Formula Sources
    ws.merge_cells(start_row=cur_r, start_column=1, end_row=cur_r, end_column=9)
    ws.cell(row=cur_r, column=1, value="三、财务定价公式与损耗/毛利/运费参数来源")
    style_range(ws, 1, cur_r, 9, cur_r, font=font_section, fill=fill_section, alignment=align_left)
    ws.row_dimensions[cur_r].height = 22
    cur_r += 1

    fin_hdrs = [(1, 1, "序号"), (2, 3, "公式 / 参数项"), (4, 4, "采用值"), (5, 6, "来源文件"), (7, 9, "业务口径说明")]
    for c1, c2, h_txt in fin_hdrs:
        if c2 > c1:
            ws.merge_cells(start_row=cur_r, start_column=c1, end_row=cur_r, end_column=c2)
        ws.cell(row=cur_r, column=c1, value=h_txt)
        style_range(ws, c1, cur_r, c2, cur_r, font=font_header, fill=fill_header, alignment=align_center, border=border_header)
    ws.row_dimensions[cur_r].height = 24
    cur_r += 1

    m_loss = float(params.get("materialLossRate", 0.03))
    p_loss = float(params.get("processingLossRate", 0.05))
    margin = float(params.get("marginRate", 0.20))
    freight = float(params.get("freightRate", 0.03))
    fin_rows = [
        (
            1,
            "材料损耗率 / 加工损耗率",
            f"{m_loss * 100:.1f}% / {p_loss * 100:.1f}%",
            "docs/报价业务规则.md (第4节) & server/pricing.ts",
            f"材料损耗 = M × {m_loss:.2f}，加工损耗 = P × {p_loss:.2f}，含税成本 C = M×{1 + m_loss:.2f} + P×{1 + p_loss:.2f}",
        ),
        (
            2,
            "目标毛利率 / 售价反算公式",
            f"{margin * 100:.1f}% (÷{1 - margin:.2f})",
            "docs/报价业务规则.md (第5节) & server/pricing.ts",
            f"含税售价 S = C ÷ (1 - {margin:.2f}) = C ÷ {1 - margin:.2f}（不使用成本加成乘法）",
        ),
        (
            3,
            "运费率（含包装材料）与舍入规则",
            f"{freight * 100:.1f}% (×{1 + freight:.2f})",
            "docs/报价业务规则.md (第5节) & server/pricing.ts",
            f"最终含税含运费单价 U = ROUND(S × {1 + freight:.2f}, 2)，先对单价四舍五入至 2 位小数再乘订单数量",
        ),
    ]
    for idx, (seq, fname, fval, forigin, fdesc) in enumerate(fin_rows):
        r = cur_r
        rf = fill_white if idx % 2 == 0 else fill_zebra
        ws.merge_cells(start_row=r, start_column=2, end_row=r, end_column=3)
        ws.merge_cells(start_row=r, start_column=5, end_row=r, end_column=6)
        ws.merge_cells(start_row=r, start_column=7, end_row=r, end_column=9)
        ws.cell(row=r, column=1, value=seq)
        ws.cell(row=r, column=2, value=fname)
        ws.cell(row=r, column=4, value=fval)
        ws.cell(row=r, column=5, value=forigin)
        ws.cell(row=r, column=7, value=fdesc)
        style_range(ws, 1, r, 1, r, font=font_body_bold, fill=rf, alignment=align_center)
        style_range(ws, 2, r, 3, r, font=font_body_bold, fill=rf, alignment=align_left)
        style_range(ws, 4, r, 4, r, font=font_conf_a, fill=fill_conf_a, alignment=align_center)
        style_range(ws, 5, r, 6, r, font=font_body, fill=rf, alignment=align_left)
        style_range(ws, 7, r, 9, r, font=font_body, fill=rf, alignment=align_left)
        ws.row_dimensions[r].height = 24
        cur_r += 1

    if audit_findings:
        append_critique_ledger(ws, cur_r + 1, widths, audit_findings)

    for idx, w in enumerate(widths, 1):
        ws.column_dimensions[get_column_letter(idx)].width = w
    ws.freeze_panes = "A6"
    setup_print(ws, landscape=True, fit_height=0)

    return {
        "summaryFormulaRow": sum_row,
        "aCount": a_cnt,
        "bCount": b_cnt,
        "cCount": c_cnt,
        "uniqueLaborCount": len(unique_labor),
        "hasMaterials": bool(material_entries),
    }


def build_single_workbook(spec: dict[str, Any], tmp_dir: str) -> tuple[openpyxl.Workbook, dict[str, Any]]:
    """Build single-drawing 3-sheet workbook: 单图BOM表, 成本分析与报价, 原始图纸."""
    wb = openpyxl.Workbook()
    pricing_mode = spec.get("pricingMode", "ai_estimate")
    params = spec.get("params", {})
    qty = int(params.get("quantity", 100))
    m_loss = float(params.get("materialLossRate", 0.03))
    p_loss = float(params.get("processingLossRate", 0.05))
    margin = float(params.get("marginRate", 0.20))
    freight = float(params.get("freightRate", 0.03))
    extra_fee = float(params.get("extraFee", 0))

    # -----------------------------------------------------------------------
    # Sheet 1: 单图BOM表 (13 cols A..M)
    # -----------------------------------------------------------------------
    ws1 = wb.active
    ws1.title = "单图BOM表"
    ws1_widths = [8, 13, 36, 12, 18, 7, 13, 12, 12, 16, 38, 14, 22]

    ws1.merge_cells("A1:M1")
    ws1["A1"] = spec.get("title", "线束工程 BOM 核对表（AI 拆图待工程确认）")
    style_range(ws1, 1, 1, 13, 1, font=font_title, fill=fill_title, alignment=align_center)
    ws1.row_dimensions[1].height = 30

    meta_list = spec.get("metadata", [])
    cur_r = 2
    if meta_list:
        # Pack up to 4 key-value pairs per row across 13 cols: (2+1), (1+2), (1+2), (1+3)
        slot_spans = [(1, 2, 3, 3), (4, 4, 5, 6), (7, 7, 8, 9), (10, 10, 11, 13)]
        for row_idx in range(0, len(meta_list), 4):
            chunk = meta_list[row_idx : row_idx + 4]
            row_texts = []
            for s_i, kv in enumerate(chunk):
                l1, l2, v1, v2 = slot_spans[s_i]
                if l2 > l1:
                    ws1.merge_cells(start_row=cur_r, start_column=l1, end_row=cur_r, end_column=l2)
                if v2 > v1:
                    ws1.merge_cells(start_row=cur_r, start_column=v1, end_row=cur_r, end_column=v2)
                ws1.cell(row=cur_r, column=l1, value=kv.get("label", ""))
                ws1.cell(row=cur_r, column=v1, value=kv.get("value", ""))
                style_range(ws1, l1, cur_r, l2, cur_r, font=font_label, fill=fill_label, alignment=align_center)
                style_range(ws1, v1, cur_r, v2, cur_r, font=font_body_bold if row_idx == 0 else font_body, fill=fill_white, alignment=align_left)
                row_texts.append((kv.get("value", ""), sum(ws1_widths[v1 - 1 : v2])))
            ws1.row_dimensions[cur_r].height = estimate_height(row_texts, min_height=24)
            cur_r += 1
    ws1.row_dimensions[cur_r].height = 8
    cur_r += 1

    bom_items = spec.get("bomItems", [])
    ws1.merge_cells(start_row=cur_r, start_column=1, end_row=cur_r, end_column=13)
    ws1.cell(row=cur_r, column=1, value=f"一、物料明细 BOM 主表（共 {len(bom_items)} 项）")
    style_range(ws1, 1, cur_r, 13, cur_r, font=font_section, fill=fill_section, alignment=align_left)
    ws1.row_dimensions[cur_r].height = 22
    cur_r += 1

    bom_headers = [
        "项号", "物料类别", "规格型号 / 描述", "指定品牌", "颜色 / 料号",
        "单位", "图纸原标注", "推算净用量", "建议下料量", "来源标记",
        "装配工艺与备注", "工程确认(OK/修改)", "工程修改意见"
    ]
    for c_idx, text in enumerate(bom_headers, 1):
        c = ws1.cell(row=cur_r, column=c_idx, value=text)
        c.font = font_header
        c.fill = fill_header
        c.alignment = align_center
        c.border = border_header
    ws1.row_dimensions[cur_r].height = 26
    cur_r += 1

    bom_start_row = cur_r
    for idx, item in enumerate(bom_items):
        r = cur_r
        tag = item.get("style", "normal")
        unit = item.get("unit", "PCS")
        net_q = item.get("netQty", 0)
        cut_q = item.get("cutQty", net_q)
        rf, tf = row_style_for_tag(tag, idx)
        row_vals = [
            item.get("itemNo", str(idx + 1)),
            item.get("category", ""),
            item.get("spec", ""),
            item.get("brand", "未指定"),
            item.get("colorOrCode", "—"),
            unit,
            item.get("drawingQty", "按需"),
            net_q,
            cut_q,
            item.get("sourceTag", "图纸BOM"),
            item.get("note", ""),
            "",
            "",
        ]
        for c_idx, val in enumerate(row_vals, 1):
            c = ws1.cell(row=r, column=c_idx, value=val)
            c.border = border_cell
            c.fill = fill_input if c_idx in (12, 13) and tag in ("normal", "muted") else rf
            c.font = font_body_bold if c_idx == 3 and tag == "normal" else tf
            if c_idx in (1, 2, 4, 6, 7, 10, 12):
                c.alignment = align_center
            elif c_idx in (8, 9):
                c.alignment = align_right if isinstance(val, (int, float)) else align_center
            else:
                c.alignment = align_left

            if c_idx in (8, 9) and isinstance(val, (int, float)):
                c.number_format = "0.000" if unit == "M" else "0"
        ws1.row_dimensions[r].height = estimate_height(
            [(row_vals[2], ws1_widths[2]), (row_vals[10], ws1_widths[10])], min_height=24
        )
        cur_r += 1
    bom_end_row = cur_r - 1

    bom_note = spec.get("bomNote") or "注：若工程调整建议下料量，「成本分析与报价」页材料成本将自动联动更新。"
    ws1.merge_cells(start_row=cur_r, start_column=1, end_row=cur_r, end_column=13)
    ws1.cell(row=cur_r, column=1, value=bom_note)
    style_range(ws1, 1, cur_r, 13, cur_r, font=font_note, fill=fill_label, alignment=align_left)
    ws1.row_dimensions[cur_r].height = 20
    cur_r += 1

    # Optional subTables
    for st in spec.get("subTables", []):
        ws1.row_dimensions[cur_r].height = 8
        cur_r += 1
        ws1.merge_cells(start_row=cur_r, start_column=1, end_row=cur_r, end_column=13)
        ws1.cell(row=cur_r, column=1, value=st["title"])
        style_range(ws1, 1, cur_r, 13, cur_r, font=font_section, fill=fill_section, alignment=align_left)
        ws1.row_dimensions[cur_r].height = 22
        cur_r += 1

        spans = st["colSpans"]
        headers = st["headers"]
        col_cursor = 1
        col_ranges = []
        for h_txt, sp in zip(headers, spans):
            c1, c2 = col_cursor, col_cursor + sp - 1
            col_ranges.append((c1, c2))
            if c2 > c1:
                ws1.merge_cells(start_row=cur_r, start_column=c1, end_row=cur_r, end_column=c2)
            ws1.cell(row=cur_r, column=c1, value=h_txt)
            style_range(ws1, c1, cur_r, c2, cur_r, font=font_header, fill=fill_header, alignment=align_center, border=border_header)
            col_cursor = c2 + 1
        ws1.row_dimensions[cur_r].height = 24
        cur_r += 1

        for r_i, row_vals in enumerate(st["rows"]):
            rf = fill_white if r_i % 2 == 0 else fill_zebra
            est_pairs = []
            for idx_col, ((c1, c2), val) in enumerate(zip(col_ranges, row_vals)):
                if c2 > c1:
                    ws1.merge_cells(start_row=cur_r, start_column=c1, end_row=cur_r, end_column=c2)
                ws1.cell(row=cur_r, column=c1, value=val)
                al = align_center if idx_col == 0 else align_left
                style_range(ws1, c1, cur_r, c2, cur_r, font=font_body_bold if idx_col == 0 else font_body, fill=rf, alignment=al)
                est_pairs.append((val, sum(ws1_widths[c1 - 1 : c2])))
            ws1.row_dimensions[cur_r].height = estimate_height(est_pairs, min_height=21)
            cur_r += 1

    # Tech requirements
    tech_reqs = spec.get("techRequirements", [])
    if tech_reqs:
        ws1.row_dimensions[cur_r].height = 8
        cur_r += 1
        ws1.merge_cells(start_row=cur_r, start_column=1, end_row=cur_r, end_column=13)
        ws1.cell(row=cur_r, column=1, value=f"图纸技术要求（共 {len(tech_reqs)} 项）")
        style_range(ws1, 1, cur_r, 13, cur_r, font=font_section, fill=fill_section, alignment=align_left)
        ws1.row_dimensions[cur_r].height = 22
        cur_r += 1
        for i_t, req in enumerate(tech_reqs, 1):
            rf = fill_white if (i_t - 1) % 2 == 0 else fill_zebra
            ws1.cell(row=cur_r, column=1, value=str(i_t))
            style_range(ws1, 1, cur_r, 1, cur_r, font=font_body_bold, fill=rf, alignment=align_center)
            ws1.merge_cells(start_row=cur_r, start_column=2, end_row=cur_r, end_column=13)
            ws1.cell(row=cur_r, column=2, value=req)
            style_range(ws1, 2, cur_r, 13, cur_r, font=font_body, fill=rf, alignment=align_left)
            ws1.row_dimensions[cur_r].height = 20
            cur_r += 1

    # Questions
    questions = spec.get("questions", [])
    if questions:
        ws1.row_dimensions[cur_r].height = 8
        cur_r += 1
        ws1.merge_cells(start_row=cur_r, start_column=1, end_row=cur_r, end_column=13)
        ws1.cell(row=cur_r, column=1, value=f"待工程确认事项（共 {len(questions)} 项）")
        style_range(ws1, 1, cur_r, 13, cur_r, font=font_section, fill=fill_section, alignment=align_left)
        ws1.row_dimensions[cur_r].height = 22
        cur_r += 1

        qh = [(1, 2, "序号"), (3, 4, "涉及项目"), (5, 9, "需要确认的问题"), (10, 13, "工程确认结论")]
        for c1, c2, h_txt in qh:
            ws1.merge_cells(start_row=cur_r, start_column=c1, end_row=cur_r, end_column=c2)
            ws1.cell(row=cur_r, column=c1, value=h_txt)
            style_range(ws1, c1, cur_r, c2, cur_r, font=font_header, fill=fill_header, alignment=align_center, border=border_header)
        ws1.row_dimensions[cur_r].height = 24
        cur_r += 1

        for q in questions:
            ws1.merge_cells(start_row=cur_r, start_column=1, end_row=cur_r, end_column=2)
            ws1.merge_cells(start_row=cur_r, start_column=3, end_row=cur_r, end_column=4)
            ws1.merge_cells(start_row=cur_r, start_column=5, end_row=cur_r, end_column=9)
            ws1.merge_cells(start_row=cur_r, start_column=10, end_row=cur_r, end_column=13)
            ws1.cell(row=cur_r, column=1, value=q.get("id", "Q"))
            ws1.cell(row=cur_r, column=3, value=q.get("subject", ""))
            ws1.cell(row=cur_r, column=5, value=q.get("question", ""))
            ws1.cell(row=cur_r, column=10, value=q.get("answer", ""))
            style_range(ws1, 1, cur_r, 2, cur_r, font=font_warn, fill=fill_warn, alignment=align_center)
            style_range(ws1, 3, cur_r, 4, cur_r, font=font_body_bold, fill=fill_white, alignment=align_left)
            style_range(ws1, 5, cur_r, 9, cur_r, font=font_body, fill=fill_white, alignment=align_left)
            style_range(ws1, 10, cur_r, 13, cur_r, font=font_body, fill=fill_input, alignment=align_left)
            ws1.row_dimensions[cur_r].height = estimate_height([
                (q.get("subject", ""), sum(ws1_widths[2:4])),
                (q.get("question", ""), sum(ws1_widths[4:9])),
            ], min_height=30)
            cur_r += 1

    # Sign-off footer
    ws1.row_dimensions[cur_r].height = 8
    cur_r += 1
    for c1, c2, text in [(1, 4, "制表（AI 拆图）：Antigravity"), (5, 9, "工程审核："), (10, 13, "确认日期：")]:
        ws1.merge_cells(start_row=cur_r, start_column=c1, end_row=cur_r, end_column=c2)
        ws1.cell(row=cur_r, column=c1, value=text)
        style_range(ws1, c1, cur_r, c2, cur_r, font=font_label, fill=fill_label, alignment=align_left)
    ws1.row_dimensions[cur_r].height = 26

    for idx, w in enumerate(ws1_widths, 1):
        ws1.column_dimensions[get_column_letter(idx)].width = w
    setup_print(ws1, landscape=True, fit_height=1)

    # -----------------------------------------------------------------------
    # Sheet 2: 成本分析与报价 (12 cols A..L with Price Sources & Confidence)
    # -----------------------------------------------------------------------
    ws2 = wb.create_sheet("成本分析与报价")
    ws2_widths = [8, 15, 34, 11, 8, 11, 13, 14, 16, 24, 19, 36]
    default_query_date = str(spec.get("queryDate", "")).strip()

    ws2.merge_cells("A1:L1")
    mode_lbl = "AI 参考估价，须人工复核" if pricing_mode == "ai_estimate" else "待采购填价"
    if spec.get("holdQuote"):
        mode_lbl = "仅供工程复核，待补价或人工核价"
    ws2["A1"] = f"{spec.get('quoteTitle') or spec.get('title', '线束成本分析与报价单')}（{mode_lbl}）"
    style_range(ws2, 1, 1, 12, 1, font=font_title, fill=fill_title, alignment=align_center)
    ws2.row_dimensions[1].height = 30

    ws2.merge_cells("A2:L2")
    ws2["A2"] = (
        "说明：浅蓝/浅绿数字均可直接覆盖修改；已按贵司标准公式（材料损耗3% / 加工损耗5% / 毛利20% / 运费3%）建立全表联动；A级浅绿=内部库，B级浅蓝=公开行情，C级琥珀黄=同类估算需询价，详见「价格数据来源说明」。"
        if pricing_mode == "ai_estimate"
        else "说明：主材含税单价以浅黄标出待填，请采购填入 G 列单价后自动计算正式报价；来源置信度详见「价格数据来源说明」。"
    )
    style_range(ws2, 1, 2, 12, 2, font=font_label, fill=fill_label, alignment=align_left)
    ws2.row_dimensions[2].height = 28

    p_cells = [
        (1, "订单数量(PCS)", True, None), (2, qty, False, "#,##0"),
        (3, "材料损耗率", True, None), (4, m_loss, False, "0.0%"),
        (5, "加工损耗率", True, None), (6, p_loss, False, "0.0%"),
        (7, "目标毛利率", True, None), (8, margin, False, "0.0%"),
        (9, "运费率(含包材)", True, None), (10, freight, False, "0.0%"),
    ]
    for c_idx, val, is_lbl, nfmt in p_cells:
        c = ws2.cell(row=3, column=c_idx, value=val)
        c.border = border_cell
        c.font = font_label if is_lbl else font_body_bold
        c.fill = fill_label if is_lbl else fill_input
        c.alignment = align_center if is_lbl else align_right
        if nfmt:
            c.number_format = nfmt
    ws2.merge_cells("K3:L3")
    ws2["K3"] = "来源审计详见「价格数据来源说明」"
    style_range(ws2, 11, 3, 12, 3, font=font_uv_bold, fill=fill_uv, alignment=align_center)
    ws2.row_dimensions[3].height = 24
    ws2.row_dimensions[4].height = 8

    # Section 1: Materials
    ws2.merge_cells("A5:L5")
    ws2["A5"] = "一、材料成本明细（用量自动联动「单图BOM表」）"
    style_range(ws2, 1, 5, 12, 5, font=font_section, fill=fill_section, alignment=align_left)
    ws2.row_dimensions[5].height = 22

    mat_hdrs = [
        "项号", "物料类别", "规格型号 / 描述", "指定品牌", "单位", "单条用量",
        "含税单价(元)", "单条材料费(元)", "核价状态", "数据来源渠道", "来源置信度", "行情区间与定价依据",
    ]
    for idx, text in enumerate(mat_hdrs, 1):
        c = ws2.cell(row=6, column=idx, value=text)
        c.font = font_header
        c.fill = fill_header
        c.alignment = align_center
        c.border = border_header
    ws2.row_dimensions[6].height = 26

    mat_start_r = 7
    main_price_cells = []
    single_material_entries: list[dict[str, Any]] = []
    seen_single_specs: set[str] = set()
    for idx, item in enumerate(bom_items):
        r = mat_start_r + idx
        bom_r = bom_start_row + idx
        unit = item.get("unit", "PCS")
        is_main = bool(item.get("isMainMaterial", True))
        tag = item.get("style", "normal")
        use_cut = isinstance(item.get("cutQty", item.get("netQty")), (int, float))
        qty_col = "I" if use_cut else "H"
        unit_p = item.get("unitPrice") if pricing_mode == "ai_estimate" else None
        if is_main and tag != "muted":
            main_price_cells.append(f"G{r}")

        src_info = infer_material_source_fields(item, pricing_mode, default_query_date)
        spec_key = str(item.get("spec", "")).strip()
        if spec_key and spec_key not in seen_single_specs:
            seen_single_specs.add(spec_key)
            single_material_entries.append({
                "spec": spec_key,
                "unit": unit,
                "unitPrice": item.get("unitPrice"),
                **src_info,
            })

        rf = fill_muted if tag == "muted" else (fill_white if idx % 2 == 0 else fill_zebra)
        status_formula = (
            f'=IF(F{r}=0, "备选(未计入)", IF(ISNUMBER(G{r}), "AI估价(待复核)", "待填单价"))'
            if pricing_mode == "ai_estimate"
            else (f'=IF(ISNUMBER(G{r}), "已维护", "待填主材价")' if is_main else f'=IF(ISNUMBER(G{r}), "已维护", "可选/辅材")')
        )
        vals = [
            f"=单图BOM表!A{bom_r}",
            f"=单图BOM表!B{bom_r}",
            f"=单图BOM表!C{bom_r}",
            f"=单图BOM表!D{bom_r}",
            f"=单图BOM表!F{bom_r}",
            f"=单图BOM表!{qty_col}{bom_r}",
            unit_p,
            f"=IF(ISNUMBER(G{r}), F{r}*G{r}, 0)",
            status_formula,
            src_info["channel"],
            src_info["confidenceLabel"],
            src_info["priceRange"],
        ]
        for c_idx, val in enumerate(vals, 1):
            c = ws2.cell(row=r, column=c_idx, value=val)
            c.border = border_cell
            if c_idx == 7:
                c.fill = fill_muted if tag == "muted" else (fill_uv if unit_p is not None else (fill_warn if is_main else fill_input))
                c.font = font_muted if tag == "muted" else (font_uv_bold if unit_p is not None else font_body_bold)
                c.alignment = align_right
                c.number_format = "0.0000"
            elif c_idx == 9:
                c.fill = fill_muted if tag == "muted" else (fill_uv if unit_p is not None else (fill_warn if is_main else rf))
                c.font = font_muted if tag == "muted" else (font_uv if unit_p is not None else (font_warn if is_main else font_body))
                c.alignment = align_center
            elif c_idx == 11:
                cf, cfont = confidence_style(src_info["confidenceLabel"])
                c.fill, c.font = cf, cfont
                c.alignment = align_center
            elif c_idx in (6, 8):
                c.fill = rf
                c.font = font_muted if tag == "muted" else (font_body_bold if c_idx == 8 else font_body)
                c.alignment = align_right
                c.number_format = ("0.000" if unit == "M" else "0") if c_idx == 6 else "0.0000"
            elif c_idx in (1, 2, 4, 5):
                c.fill = rf
                c.font = font_muted if tag == "muted" else font_body
                c.alignment = align_center
            else:
                c.fill = rf
                c.font = font_muted if tag == "muted" else (font_body_bold if c_idx == 3 else font_body)
                c.alignment = align_left
        ws2.row_dimensions[r].height = estimate_height(
            [(src_info["channel"], ws2_widths[9]), (src_info["priceRange"], ws2_widths[11])],
            min_height=24,
        )

    mat_end_r = mat_start_r + len(bom_items) - 1
    mat_sub_r = mat_end_r + 1
    ws2.merge_cells(start_row=mat_sub_r, start_column=1, end_row=mat_sub_r, end_column=7)
    ws2.cell(row=mat_sub_r, column=1, value="材料成本小计 (M)")
    style_range(ws2, 1, mat_sub_r, 7, mat_sub_r, font=font_body_bold, fill=fill_label, alignment=align_right)
    ws2.cell(row=mat_sub_r, column=8, value=f"=SUM(H{mat_start_r}:H{mat_end_r})" if bom_items else 0)
    ws2.cell(row=mat_sub_r, column=8).font = font_body_bold
    ws2.cell(row=mat_sub_r, column=8).fill = fill_label
    ws2.cell(row=mat_sub_r, column=8).alignment = align_right
    ws2.cell(row=mat_sub_r, column=8).number_format = "0.0000"
    ws2.cell(row=mat_sub_r, column=8).border = border_cell

    ws2.merge_cells(start_row=mat_sub_r, start_column=9, end_row=mat_sub_r, end_column=12)
    if main_price_cells:
        blank_expr = "+".join(f"COUNTBLANK({cell})" for cell in main_price_cells)
        hint_expr = f'=IF(({blank_expr})>0, "⚠️ 尚有 "&({blank_expr})&" 项主材未填单价", "🤖 主材参考单价已齐全（签约前请采购复核）")'
    else:
        hint_expr = "已汇总材料成本"
    ws2.cell(row=mat_sub_r, column=9, value=hint_expr)
    style_range(
        ws2, 9, mat_sub_r, 12, mat_sub_r,
        font=font_uv_bold if pricing_mode == "ai_estimate" else font_warn,
        fill=fill_uv if pricing_mode == "ai_estimate" else fill_warn,
        alignment=align_left,
    )
    ws2.row_dimensions[mat_sub_r].height = 24

    # Section 2: Labor
    labor_items = spec.get("laborItems", [])
    l_sec_r = mat_sub_r + 2
    ws2.row_dimensions[mat_sub_r + 1].height = 8
    ws2.merge_cells(start_row=l_sec_r, start_column=1, end_row=l_sec_r, end_column=12)
    ws2.cell(row=l_sec_r, column=1, value=f"二、加工工艺成本明细（共 {len(labor_items)} 道工序，点数与单价均可微调）")
    style_range(ws2, 1, l_sec_r, 12, l_sec_r, font=font_section, fill=fill_section, alignment=align_left)
    ws2.row_dimensions[l_sec_r].height = 22

    l_hdr_r = l_sec_r + 1
    l_hdrs = [
        "序号", "工序名称", "本图点数计算说明", "单位", "工价依据来源", "点数/数量",
        "参考工价(元)", "单项工费(元)", "核价状态", "来源置信度", "费率依据说明", "工程/核价调整意见",
    ]
    for idx, text in enumerate(l_hdrs, 1):
        c = ws2.cell(row=l_hdr_r, column=idx, value=text)
        c.font = font_header
        c.fill = fill_header
        c.alignment = align_center
        c.border = border_header
    ws2.row_dimensions[l_hdr_r].height = 26

    l_start_r = l_hdr_r + 1
    for idx, op in enumerate(labor_items):
        r = l_start_r + idx
        rf = fill_white if idx % 2 == 0 else fill_zebra
        is_pending = op.get("status", "") == "待确认"
        l_info = infer_labor_source_fields(op)
        vals = [
            op.get("seq", idx + 1),
            op.get("name", ""),
            op.get("desc", ""),
            op.get("unit", "点"),
            l_info["origin"],
            op.get("points", 0),
            op.get("rate", 0),
            f"=F{r}*G{r}",
            op.get("status", "基线价"),
            l_info["confidenceLabel"],
            l_info["rateBasis"],
            op.get("comment", ""),
        ]
        for c_idx, val in enumerate(vals, 1):
            c = ws2.cell(row=r, column=c_idx, value=val)
            c.border = border_cell
            if c_idx in (6, 7, 12):
                c.fill = fill_input
            elif c_idx == 9 and is_pending:
                c.fill = fill_warn
            elif c_idx == 10:
                cf, cfont = confidence_style(l_info["confidenceLabel"])
                c.fill, c.font = cf, cfont
            else:
                c.fill = rf

            if c_idx != 10:
                c.font = font_warn if (c_idx == 9 and is_pending) else (font_body_bold if c_idx in (2, 8) else font_body)

            if c_idx in (1, 4, 9, 10):
                c.alignment = align_center
            elif c_idx in (6, 7, 8):
                c.alignment = align_right
            else:
                c.alignment = align_left

            if c_idx == 6:
                c.number_format = "0"
            elif c_idx == 7:
                c.number_format = "0.00"
            elif c_idx == 8:
                c.number_format = "0.0000"
        ws2.row_dimensions[r].height = estimate_height(
            [(op.get("desc", ""), ws2_widths[2]), (l_info["rateBasis"], ws2_widths[10])],
            min_height=22,
        )

    l_end_r = l_start_r + len(labor_items) - 1
    l_sub_r = l_end_r + 1
    ws2.merge_cells(start_row=l_sub_r, start_column=1, end_row=l_sub_r, end_column=7)
    ws2.cell(row=l_sub_r, column=1, value="加工费小计 (P)")
    style_range(ws2, 1, l_sub_r, 7, l_sub_r, font=font_body_bold, fill=fill_label, alignment=align_right)
    ws2.cell(row=l_sub_r, column=8, value=f"=SUM(H{l_start_r}:H{l_end_r})" if labor_items else 0)
    ws2.cell(row=l_sub_r, column=8).font = font_body_bold
    ws2.cell(row=l_sub_r, column=8).fill = fill_label
    ws2.cell(row=l_sub_r, column=8).alignment = align_right
    ws2.cell(row=l_sub_r, column=8).number_format = "0.0000"
    ws2.cell(row=l_sub_r, column=8).border = border_cell
    ws2.merge_cells(start_row=l_sub_r, start_column=9, end_row=l_sub_r, end_column=12)
    ws2.cell(row=l_sub_r, column=9, value=f"已覆盖本图全流程 {len(labor_items)} 道工序")
    style_range(ws2, 9, l_sub_r, 12, l_sub_r, font=font_note, fill=fill_label, alignment=align_left)
    ws2.row_dimensions[l_sub_r].height = 24

    # Section 3: Cost Summary
    s_sec_r = l_sub_r + 2
    ws2.row_dimensions[l_sub_r + 1].height = 8
    ws2.merge_cells(start_row=s_sec_r, start_column=1, end_row=s_sec_r, end_column=12)
    ws2.cell(row=s_sec_r, column=1, value="三、含税成本与对外报价汇总（严格遵循贵司公式：含税成本 → ÷(1-毛利) → ×(1+运费)）")
    style_range(ws2, 1, s_sec_r, 12, s_sec_r, font=font_section, fill=fill_section, alignment=align_left)
    ws2.row_dimensions[s_sec_r].height = 22

    s_hdr_r = s_sec_r + 1
    for c1, c2, h_txt in [(1, 3, "项目"), (4, 7, "计算公式说明"), (8, 8, "金额(元)"), (9, 12, "备注")]:
        if c2 > c1:
            ws2.merge_cells(start_row=s_hdr_r, start_column=c1, end_row=s_hdr_r, end_column=c2)
        ws2.cell(row=s_hdr_r, column=c1, value=h_txt)
        style_range(ws2, c1, s_hdr_r, c2, s_hdr_r, font=font_header, fill=fill_header, alignment=align_center, border=border_header)
    ws2.row_dimensions[s_hdr_r].height = 24

    r_m = s_hdr_r + 1
    r_ml = r_m + 1
    r_p = r_m + 2
    r_pl = r_m + 3
    r_c = r_m + 4
    r_s = r_m + 5
    r_f = r_m + 6
    r_u = r_m + 7
    r_t = r_m + 8

    sum_defs = [
        (r_m, "材料成本小计 (M)", "直接引用材料明细小计", f"=H{mat_sub_r}", "0.0000", "不含材料损耗", "normal"),
        (r_ml, "材料损耗", "= M × 材料损耗率", f"=H{r_m}*$D$3", "0.0000", "按材料成本小计 M 计提", "normal"),
        (r_p, "加工费小计 (P)", "直接引用加工工艺小计", f"=H{l_sub_r}", "0.0000", "全部加工工序合计", "normal"),
        (r_pl, "加工损耗", "= P × 加工损耗率", f"=H{r_p}*$F$3", "0.0000", "按加工费小计 P 计提", "normal"),
        (r_c, "产品含税成本 (C)", "= M + 材料损耗 + P + 加工损耗", f"=SUM(H{r_m}:H{r_pl})", "0.0000", "含税生产总成本", "sub"),
        (r_s, "产品含税售价 (S)", "= C ÷ (1 - 目标毛利率)", f"=H{r_c}/(1-$H$3)", "0.0000", "按目标毛利率反算售价", "normal"),
        (r_f, "运费（含包装材料）", "= S × 运费率", f"=H{r_s}*$J$3", "0.0000", "包装材料已含在运费中", "normal"),
        (r_u, "最终含税含运费单价 (U)", "= ROUND(S + 运费, 2)", f"=ROUND(H{r_s}+H{r_f}, 2)", "0.00",
         "AI 参考含税含运费单价（待复核）" if pricing_mode == "ai_estimate" else "未填齐主材前仅为加工底价", "final"),
        (r_t, "订单总价", "= ROUND(U × 订单数量, 2)" if extra_fee == 0 else f"= ROUND(U × 订单数量 + {extra_fee}, 2)",
         f"=ROUND(H{r_u}*$B$3, 2)" if extra_fee == 0 else f"=ROUND(H{r_u}*$B$3+{extra_fee}, 2)", "#,##0.00",
         f'="按订单数量 "&TEXT($B$3,"#,##0")&" 条核算"', "final"),
    ]
    for r, lbl, desc, expr, nfmt, note, skind in sum_defs:
        ws2.merge_cells(start_row=r, start_column=1, end_row=r, end_column=3)
        ws2.merge_cells(start_row=r, start_column=4, end_row=r, end_column=7)
        ws2.merge_cells(start_row=r, start_column=9, end_row=r, end_column=12)
        ws2.cell(row=r, column=1, value=lbl)
        # Column D describes the calculation in plain text, not executable Excel syntax.
        ws2.cell(row=r, column=4, value=desc).data_type = "s"
        if spec.get("holdQuote") and r in (r_s, r_f, r_u, r_t):
            expr = "待核价"
            note = "存在未确认项，请核价后重新生成"
        ws2.cell(row=r, column=8, value=expr)
        ws2.cell(row=r, column=9, value=note)
        if skind == "final":
            rf, lf_f, amt_f = fill_highlight, font_total, font_total
        elif skind == "sub":
            rf, lf_f, amt_f = fill_label, font_body_bold, font_body_bold
        else:
            idx_s = r - r_m
            rf = fill_white if idx_s % 2 == 0 else fill_zebra
            lf_f = font_body_bold if idx_s in (0, 2, 5) else font_body
            amt_f = lf_f
        style_range(ws2, 1, r, 3, r, font=lf_f, fill=rf, alignment=align_left)
        style_range(ws2, 4, r, 7, r, font=font_body, fill=rf, alignment=align_left)
        style_range(ws2, 8, r, 8, r, font=amt_f, fill=rf, alignment=align_right)
        ws2.cell(row=r, column=8).number_format = nfmt
        style_range(ws2, 9, r, 12, r, font=font_uv_bold if r == r_u else font_body, fill=rf, alignment=align_left)
        ws2.row_dimensions[r].height = 24 if skind == "final" else 21

    # Section 4: Comparisons / Sensitivity
    comparisons = spec.get("comparisons", [])
    if comparisons:
        c_sec_r = r_t + 2
        ws2.row_dimensions[r_t + 1].height = 8
        ws2.merge_cells(start_row=c_sec_r, start_column=1, end_row=c_sec_r, end_column=12)
        ws2.cell(row=c_sec_r, column=1, value="四、AI 报价敏感性 / 方案对比参考（随顶部损耗/毛利/运费及数量联动）")
        style_range(ws2, 1, c_sec_r, 12, c_sec_r, font=font_section, fill=fill_section, alignment=align_left)
        ws2.row_dimensions[c_sec_r].height = 22

        c_hdr_r = c_sec_r + 1
        for c1, c2, h_txt in [(1, 2, "价格档位"), (3, 7, "假设条件说明"), (8, 8, "参考含税单价(元/条)"), (9, 12, "订单参考总价(元)")]:
            if c2 > c1:
                ws2.merge_cells(start_row=c_hdr_r, start_column=c1, end_row=c_hdr_r, end_column=c2)
            ws2.cell(row=c_hdr_r, column=c1, value=h_txt)
            style_range(ws2, c1, c_hdr_r, c2, c_hdr_r, font=font_header, fill=fill_header, alignment=align_center, border=border_header)
        ws2.row_dimensions[c_hdr_r].height = 24

        for idx_c, cmp in enumerate(comparisons):
            r = c_hdr_r + 1 + idx_c
            ws2.merge_cells(start_row=r, start_column=1, end_row=r, end_column=2)
            ws2.merge_cells(start_row=r, start_column=3, end_row=r, end_column=7)
            ws2.merge_cells(start_row=r, start_column=9, end_row=r, end_column=12)
            ws2.cell(row=r, column=1, value=cmp.get("tier", ""))
            ws2.cell(row=r, column=3, value=cmp.get("assumption", ""))
            if cmp.get("useMainTable"):
                u_expr = f"=H{r_u}"
                t_expr = f"=H{r_t}"
            else:
                mc = cmp.get("materialCost")
                lc = cmp.get("laborCost")
                m_expr = str(mc) if mc is not None else f"H{r_m}*{cmp.get('materialScale', 1)}"
                l_expr = str(lc) if lc is not None else f"H{r_p}*{cmp.get('laborScale', 1)}"
                u_expr = f"=ROUND((({m_expr})*(1+$D$3)+({l_expr})*(1+$F$3))/(1-$H$3)*(1+$J$3), 2)"
                ext = cmp.get("extraFee", 0)
                t_expr = f"=ROUND(H{r}*$B$3+{ext}, 2)" if ext else f"=ROUND(H{r}*$B$3, 2)"
            ws2.cell(row=r, column=8, value=u_expr)
            ws2.cell(row=r, column=9, value=t_expr)

            is_mid = bool(cmp.get("useMainTable"))
            rf = fill_uv if is_mid else (fill_white if idx_c % 2 == 0 else fill_zebra)
            tf = font_uv_bold if is_mid else font_body_bold
            style_range(ws2, 1, r, 2, r, font=tf, fill=rf, alignment=align_left)
            style_range(ws2, 3, r, 7, r, font=font_body, fill=rf, alignment=align_left)
            style_range(ws2, 8, r, 8, r, font=tf, fill=rf, alignment=align_right)
            ws2.cell(row=r, column=8).number_format = "0.00"
            style_range(ws2, 9, r, 12, r, font=tf, fill=rf, alignment=align_right)
            ws2.cell(row=r, column=9).number_format = "#,##0.00"
            ws2.row_dimensions[r].height = estimate_height([(cmp.get("assumption", ""), sum(ws2_widths[2:7]))], min_height=24)

    for idx, w in enumerate(ws2_widths, 1):
        ws2.column_dimensions[get_column_letter(idx)].width = w
    ws2.freeze_panes = "A4"
    setup_print(ws2, landscape=True, fit_height=1)

    # -----------------------------------------------------------------------
    # Sheet 3: 价格数据来源说明
    # -----------------------------------------------------------------------
    has_price_sources_sheet = bool(spec.get("includePriceSourcesSheet", True))
    src_audit_meta: dict[str, Any] = {}
    if has_price_sources_sheet:
        src_audit_meta = build_price_sources_sheet(
            wb=wb,
            title=spec.get("quoteTitle") or spec.get("title", "线束BOM与报价"),
            material_entries=single_material_entries,
            labor_entries=labor_items,
            params=params,
            cost_sheet_name="成本分析与报价",
            mat_start_r=mat_start_r,
            mat_end_r=mat_end_r,
            conf_col="K",
            cost_col="H",
            total_mat_cell=f"H{mat_sub_r}",
            pricing_mode=pricing_mode,
            audit_findings=spec.get('auditFindings'),
        )

    # -----------------------------------------------------------------------
    # Sheet 4: 原始图纸
    # -----------------------------------------------------------------------
    embedded_count = 0
    if spec.get("embedImages", True) and spec.get("sources"):
        embedded_count = build_images_sheet(
            wb,
            "原始图纸",
            f"原始工程图纸 — {spec.get('title', '')}",
            spec["sources"],
            tmp_dir,
        )

    meta = {
        "mode": "single",
        "holdQuote": bool(spec.get("holdQuote")),
        "expectedImages": embedded_count,
        "hasPriceSourcesSheet": has_price_sources_sheet,
        "priceSourceMeta": src_audit_meta,
        "params": {
            "quantity": to_dec(qty),
            "materialLossRate": to_dec(m_loss),
            "processingLossRate": to_dec(p_loss),
            "marginRate": to_dec(margin),
            "freightRate": to_dec(freight),
            "extraFee": to_dec(extra_fee),
        },
        "bomItems": bom_items,
        "laborItems": labor_items,
        "comparisons": comparisons,
        "pricingMode": pricing_mode,
        "quoteRefs": {
            "r_m": r_m, "r_p": r_p, "r_c": r_c, "r_s": r_s, "r_f": r_f, "r_u": r_u, "r_t": r_t,
            "mat_start_r": mat_start_r, "mat_end_r": mat_end_r,
        },
    }
    return wb, meta


_ROOT = Path(__file__).resolve().parents[4]
if not (_ROOT / "server/ai_quote/material_identity.py").is_file():
    raise ImportError("报价包缺少 server/ai_quote/material_identity.py")
if str(_ROOT) not in sys.path:
    sys.path.insert(0, str(_ROOT))
from server.ai_quote.material_identity import (clean_material, material_key_parts,
                                               normalize_material_spec_key, select_price)


def batch_material_key(item, item_key=None, index=None):
    return material_key_parts(item, item_key or item.get("_drawing", "single"),
                              item.get("_line", 0) if index is None else index)


def batch_price(item, pricing):
    return 0 if item.get("customerSupplied") else item.get("unitPrice") if pricing == "ai_estimate" else None


def batch_table(wb, name, title, note, headers, header=3):
    ws = wb.create_sheet(name)
    ws.sheet_view.showGridLines = False
    for row, value, fill, font in [(1, f"{title} — {name}", fill_title, font_title),
                                   (2, note, fill_label, font_label)]:
        ws.merge_cells(start_row=row, start_column=1, end_row=row, end_column=len(headers))
        ws.cell(row, 1, value)
        style_range(ws, 1, row, len(headers), row, fill=fill, font=font, alignment=align_left)
        ws.row_dimensions[row].height = 28
    for col, label in enumerate(headers, 1):
        ws.cell(header, col, label)
        ws.column_dimensions[get_column_letter(col)].width = max(12, min(38, len(label) * 2 + 8))
    style_range(ws, 1, header, len(headers), header, fill=fill_header, font=font_header, alignment=align_center)
    ws.freeze_panes = f"C{header + 1}"
    setup_print(ws)
    return ws


def build_batch_workbook(spec: dict[str, Any], tmp_dir: str) -> tuple[openpyxl.Workbook, dict[str, Any]]:
    wb = openpyxl.Workbook()
    wb.remove(wb.active)
    title = spec.get("title", "线束批量套组")
    pricing = spec.get("pricingMode", "ai_estimate")
    is_set = bool(spec.get("batchSummaryIsSet", True))
    raw_params = spec.get("params", {})
    defaults = dict(quantity=100, materialLossRate=.03, processingLossRate=.05,
                    marginRate=.20, freightRate=.03, extraFee=0)
    params = {key: to_dec(raw_params.get(key, default)) for key, default in defaults.items()}
    drawings = [
        {**item, "itemKey": item.get("itemKey") or f"P{i:02}", "included": item.get("included", not item.get("excludeFromSummaryBom")),
         "qtyPerSet": int(item.get("qtyPerSet", 1)), "quantity": int(item.get("quantity", 1))}
        for i, item in enumerate(spec.get("drawings", []), 1)
    ]
    keys = [item["itemKey"] for item in drawings]
    if len(keys) != len(set(keys)) or any(not re.fullmatch(r"P[0-9]+", key) for key in keys):
        raise ValueError("产品 ID 必须唯一且采用 P01 格式")
    if any(item["qtyPerSet"] < 1 or item["quantity"] < 0 for item in drawings):
        raise ValueError("图纸数量无效")

    for item in drawings:
        item["bomItems"] = [dict(clean_material(row), _drawing=item["itemKey"], _line=i)
                            for i, row in enumerate(item.get("bomItems", []))]
    bom_rows = [(item, row) for item in drawings for row in item.get("bomItems", [])]
    labor_rows = [(item, row) for item in drawings for row in item.get("laborItems", [])]
    groups = {}
    for item, row in bom_rows:
        if item["included"]:
            group = groups.setdefault(batch_material_key(row), {"code": f"M{len(groups) + 1:02}", "members": [], "parts": {}})
            group["members"].append(row)
            group["parts"][item["itemKey"]] = item["partNo"]

    for group in groups.values():
        group["row"], group["conflict"] = select_price(group["members"])

    holds = {}
    for item in drawings:
        missing = any(to_dec(row.get("cutQty", row.get("netQty"))) > 0 and (
            batch_price(groups[batch_material_key(row)]["row"] if item["included"] else row, pricing) is None
        ) for row in item.get("bomItems", []))
        pending = any(to_dec(row.get("points")) > 0 and (row.get("rate") is None or row.get("status") == "待确认")
                      for row in item.get("laborItems", []))
        holds[item["itemKey"]] = bool(item.get("holdQuote") or missing or pending or pricing != "ai_estimate")
    included = [item for item in drawings if item["included"]]
    hold = bool(spec.get("holdQuote") or pricing != "ai_estimate" or not included
                or any(holds[item["itemKey"]] for item in included))
    formulas = []

    def put(ws, row, values, numeric=()):
        for col, value in enumerate(values, 1):
            cell = ws.cell(row, col, value)
            if isinstance(value, str) and value.startswith("="):
                cell.data_type = "s"
            if col in numeric:
                cell.number_format = "#,##0.0000"
        style_range(ws, 1, row, len(values), row, fill=fill_white if row % 2 else fill_zebra,
                    font=font_body, alignment=align_left)

    def formula(ws, cell, value):
        ws[cell] = value
        formulas.append((ws.title, cell, value))

    quote = batch_table(wb, "整套报价汇总", title,
        "待核价：计入图纸存在缺价、待核工序、阻断项或未完成项。" if hold else
        spec.get("subtitle", "采购单价在「整套汇总BOM」维护。"), [
        "产品ID", "客户图号", "产品名称", "装机状态", "每套根数" if is_set else "订单根数",
        "订单总根数", "单根材料费 M", "材料损耗", "单根加工费 P", "加工损耗", "单根成本 C",
        "单根售价 S", "运费", "单根最终含税单价 U", "单套小计", "订单总价", "核价说明", "有效每套根数",
    ], 6)
    put(quote, 3, [spec.get("quantityLabel", "订单套数" if is_set else "订单总根数"),
        params["quantity"] if is_set else None, "材料损耗率", params["materialLossRate"],
        "加工损耗率", params["processingLossRate"], "目标毛利率", params["marginRate"],
        "运费率", params["freightRate"], "附加一次费用", params["extraFee"]])
    for col in "DFHJ":
        quote[f"{col}3"].number_format = "0.0%"
    bom = batch_table(wb, "整套汇总BOM", title, "K 列维护计入物料的含税采购单价。", [
        "序号", "物料键", "物料类别", "规格型号 / 描述", "指定品牌", "颜色/线芯", "单位",
        "单套净量合计", "单套下料合计", "订单总采购量", "含税采购单价(输入)", "材料费小计",
        "适用图号", "数据来源渠道", "来源置信度", "行情区间与定价依据", "采购核对",
    ])
    detail = batch_table(wb, "单图明细BOM", title, "计入物料引用汇总 BOM 的采购价，参考行保留原单价。", [
        "产品ID", "客户图号", "物料键", "装机状态", "项号", "物料类别", "规格型号 / 描述",
        "品牌", "颜色/分配", "单位", "图纸原标注", "单根净量", "单根下料量", "含税单价", "单根材料费",
        "有效每套根数", "有效订单根数", "单套净量", "单套下料量", "订单下料量", "备注",
    ])
    labor = batch_table(wb, "单图工艺明细", title, "点数与工价联动计算加工费。", [
        "产品ID", "客户图号", "工序名称", "单位", "点数", "参考工价", "单根工费", "工价来源", "状态", "计算说明",
    ])
    questions = batch_table(wb, "待工程确认疑点清单", title, "工程与采购复核记录。", [
        "编号", "涉及图号", "问题类别", "严重度", "审图发现", "处理状态", "待确认问题", "确认结论",
    ])
    q_end, d_end, l_end, b_end = 6 + len(drawings), 3 + len(bom_rows), 3 + len(labor_rows), 3 + len(groups)
    for r, item in enumerate(drawings, 7):
        last = "待核价" if holds[item["itemKey"]] else None
        put(quote, r, [item["itemKey"], str(item["partNo"]), item.get("name", ""),
            "计入" if item["included"] else "仅参考", item["qtyPerSet" if is_set else "quantity"],
            *[None] * 8, last, last if item["included"] and is_set else None, last if item["included"] else None,
            item.get("note", "")], range(7, 17))
        formula(quote, f"R{r}", f'=IF(D{r}="计入",E{r},0)' if is_set else "=0")
        formula(quote, f"F{r}", f"=R{r}*$B$3" if is_set else f'=IF(D{r}="计入",E{r},0)')
        formula(quote, f"G{r}", f"=SUMIFS(单图明细BOM!$O$4:$O${d_end},单图明细BOM!$A$4:$A${d_end},A{r})" if bom_rows else "=0")
        formula(quote, f"I{r}", f"=SUMIFS(单图工艺明细!$G$4:$G${l_end},单图工艺明细!$A$4:$A${l_end},A{r})" if labor_rows else "=0")
        for col, expression in {"H": f"G{r}*$D$3", "J": f"I{r}*$F$3", "K": f"SUM(G{r}:J{r})",
                                "L": f"K{r}/(1-$H$3)", "M": f"L{r}*$J$3"}.items():
            formula(quote, f"{col}{r}", f"={expression}")
        if not last:
            formula(quote, f"N{r}", f"=ROUND(L{r}+M{r},2)")
            if is_set:
                formula(quote, f"O{r}", f"=ROUND(N{r}*R{r},2)")
            formula(quote, f"P{r}", f"=ROUND(N{r}*F{r},2)")

    total = q_end + 1
    quote[f"A{total}"] = "整套合计" if is_set else "整单合计"
    formula(quote, f"F{total}", f"=SUM(F7:F{q_end})" if drawings else "=0")
    if not is_set:
        formula(quote, "B3", f"=F{total}")
    for col in "GI":
        formula(quote, f"{col}{total}", f"=SUMPRODUCT({col}7:{col}{q_end},F7:F{q_end})" if drawings else "=0")
    if hold:
        for col in ("NOP" if is_set else "NP"):
            quote[f"{col}{total}"] = "待核价"
    else:
        if is_set:
            formula(quote, f"O{total}", f"=SUM(O7:O{q_end})")
            formula(quote, f"N{total}", f"=O{total}")
        base = f"O{total}*$B$3" if is_set else f"SUM(P7:P{q_end})"
        formula(quote, f"P{total}", f"=ROUND({base},2)+$L$3")
    if drawings:
        quote[f"A{total+1}"] = "已核参考小计"
        formula(quote, f"P{total+1}", f"=SUM(P7:P{q_end})")
    for r in range(7, total + 2):
        for col in "NOP":
            quote[f"{col}{r}"].number_format = "#,##0.00"
    style_range(quote, 1, total, 18, total, font=font_total, fill=fill_highlight, alignment=align_right)

    comparisons = spec.get("batchComparisons", [])
    if comparisons:
        row = total + 3
        put(quote, row, ["档位", "测算口径", "参考含税套价" if is_set else "参考均价", "订单参考总价", "备注"])
        style_range(quote, 1, row, 5, row, font=font_header, fill=fill_header, alignment=align_center)
        for r, comparison in enumerate(comparisons, row + 1):
            put(quote, r, [comparison.get("tier", ""), comparison.get("assumption", ""),
                "待核价" if hold else None, "待核价" if hold else None, comparison.get("note", "")])
            for col in "CD":
                quote[f"{col}{r}"].number_format = "#,##0.00"
            if hold:
                continue
            if comparison.get("useMainTable"):
                if is_set:
                    formula(quote, f"C{r}", f"=N{total}")
                else:
                    formula(quote, f"C{r}", f"=IF(F{total}>0,D{r}/F{total},0)")
                formula(quote, f"D{r}", f"=P{total}")
                continue
            material_scale = to_dec(comparison.get("materialScale", 1))
            labor_scale = to_dec(comparison.get("laborScale", 1))
            extra = to_dec(comparison.get("extraFee", 0))
            parts = [
                f"ROUND((G{i}*{material_scale}*(1+$D$3)+I{i}*{labor_scale}*(1+$F$3))"
                f"/(1-$H$3)*(1+$J$3),2)*{'R' if is_set else 'F'}{i}"
                for i in range(7, q_end + 1)
            ]
            amount = "+".join(parts)
            if is_set:
                formula(quote, f"C{r}", f"={amount}")
                formula(quote, f"D{r}", f"=ROUND(C{r}*$B$3,2)+{extra}")
            else:
                formula(quote, f"D{r}", f"=ROUND({amount},2)+{extra}")
                formula(quote, f"C{r}", f"=IF(F{total}>0,ROUND(D{r}/F{total},2),0)")

    for r, (item, row) in enumerate(bom_rows, 4):
        group = groups.get(batch_material_key(row)) if item["included"] else None
        put(detail, r, [item["itemKey"], str(item["partNo"]), group["code"] if group else "", None,
            row.get("itemNo", ""), row.get("category", ""), row.get("spec", ""), row.get("brand", ""),
            row.get("colorOrCode", ""), row.get("unit", "PCS"), row.get("drawingQty", ""), row.get("netQty", 0),
            row.get("cutQty", row.get("netQty", 0)), None if group else batch_price(row, pricing),
            *[None] * 6, row.get("note", "")], range(12, 21))
        match = f"MATCH(A{r},整套报价汇总!$A$7:$A${q_end},0)"
        for col, source in [("D", "D"), ("P", "R"), ("Q", "F")]:
            formula(detail, f"{col}{r}", f"=INDEX(整套报价汇总!${source}$7:${source}${q_end},{match})")
        if group:
            price = f"INDEX(整套汇总BOM!$K$4:$K${b_end},MATCH(C{r},整套汇总BOM!$B$4:$B${b_end},0))"
            formula(detail, f"N{r}", f'=IF(ISBLANK({price}),"",{price})')
        for col, expression in {"O": f"IF(ISNUMBER(N{r}),M{r}*N{r},0)", "R": f"L{r}*P{r}",
                                "S": f"M{r}*P{r}", "T": f"M{r}*Q{r}"}.items():
            formula(detail, f"{col}{r}", f"={expression}")

    audit_materials = []
    for r, group in enumerate(groups.values(), 4):
        row = group["row"]
        price = batch_price(row, pricing)
        source = infer_material_source_fields(row, pricing, str(spec.get("queryDate", "")))
        audit_materials.append({**row, **source, "unitPrice": price})
        put(bom, r, [r - 3, group["code"], row.get("category", ""), row.get("spec", ""),
            row.get("brand", ""), row.get("colorOrCode", ""), row.get("unit", "PCS"), None, None, None, price,
            None, "、".join(map(str, group["parts"].values())), source["channel"],
            source["confidenceLabel"], source["priceRange"], source["reviewAdvice"]], range(8, 13))
        bom[f"K{r}"].fill = fill_input
        bom[f"O{r}"].fill, bom[f"O{r}"].font = confidence_style(source["confidenceLabel"])
        for col, source_col in [("H", "R"), ("I", "S"), ("J", "T")]:
            formula(bom, f"{col}{r}", f'=SUMIFS(单图明细BOM!${source_col}$4:${source_col}${d_end},'
                    f'单图明细BOM!$C$4:$C${d_end},B{r},单图明细BOM!$D$4:$D${d_end},"计入")')
        formula(bom, f"L{r}", f"=IF(ISNUMBER(K{r}),K{r}*{'I' if is_set else 'J'}{r},0)")
    bom[f"A{b_end + 1}"] = "材料成本合计"
    formula(bom, f"L{b_end + 1}", f"=SUM(L4:L{b_end})" if groups else "=0")

    for r, (item, row) in enumerate(labor_rows, 4):
        put(labor, r, [item["itemKey"], str(item["partNo"]), row.get("name", ""), row.get("unit", "点"),
            row.get("points", 0), row.get("rate"), None, row.get("source", ""), row.get("status", ""),
            row.get("desc", "")], (6, 7))
        formula(labor, f"G{r}", f"=E{r}*F{r}")
    for r, row in enumerate(spec.get("questions", []), 4):
        put(questions, r, [row.get("id", f"Q{r-3}"), row.get("partNo", ""), row.get("subject", ""),
            row.get("severity", ""), row.get("finding", row.get("question", "")), row.get("defaultHandling", ""),
            row.get("question", ""), row.get("answer", "")])
    for r, row in enumerate(spec.get("auditFindings", []), questions.max_row + 1):
        source = '规则提示' if row.get('origin') == 'rule' else '反方复核'
        put(questions, r, [row.get("id", ""), row.get("partNo", ""), source + ' · ' + row.get("category", ""),
            row.get("severity", ""), row.get("finding", row.get("issue", "")), row.get("status", ""),
            row.get("recommendation", row.get("suggestion", "")), ""])
    has_sources = bool(spec.get("includePriceSourcesSheet", True))
    audit_meta = {}
    if has_sources:
        audit_meta = build_price_sources_sheet(
            wb=wb, title=title, material_entries=audit_materials,
            labor_entries=[row for item, row in labor_rows if item["included"]],
            params=raw_params, cost_sheet_name=bom.title, mat_start_r=4, mat_end_r=b_end,
            conf_col="O", cost_col="L", total_mat_cell=f"L{b_end + 1}", pricing_mode=pricing,
        )
    embed = bool(spec.get("embedImages", True))
    sources = spec.get("sources", [])
    if embed:
        build_images_sheet(wb, "原始图纸汇总", f"原始工程图纸汇总 — {title}",
                           sources, tmp_dir, compress=len(sources) > 8)
    return wb, {
        "mode": "batch", "expectedImages": len(sources) if embed else 0, "hasImagesSheet": embed,
        "hasPriceSourcesSheet": has_sources, "priceSourceMeta": audit_meta,
        "params": params, "isSetMode": is_set, "drawings": drawings, "pricingMode": pricing,
        "holdQuote": hold, "holds": holds, "formulaCells": formulas, "groups": groups, "totalRow": total,
    }


def verify_batch_workbook(wb, meta, media, report):
    expected = ["整套报价汇总", "整套汇总BOM", "单图明细BOM", "单图工艺明细", "待工程确认疑点清单"]
    if meta["hasPriceSourcesSheet"]:
        expected.append("价格数据来源说明")
    if meta["hasImagesSheet"]:
        expected.append("原始图纸汇总")
    if wb.sheetnames != expected:
        raise AssertionError(f"Sheet mismatch: {wb.sheetnames} != {expected}")
    for name, cell, value in meta["formulaCells"]:
        if wb[name][cell].value != value:
            raise AssertionError(f"Formula mismatch at {name}!{cell}")
    # Quantity follows quote input columns F/R; price follows BOM input K.
    # These input columns never reference the aggregate cost columns.
    bom = wb["整套汇总BOM"]
    prices = {}
    for r, (key, group) in enumerate(meta["groups"].items(), 4):
        if (not str(bom[f"O{r}"].value).startswith(("A级", "B级", "C级"))
                or bom[f"B{r}"].value != group["code"] or bom[f"K{r}"].data_type == "f"):
            raise AssertionError(f"Invalid material data at {bom.title}!{r}")
        prices[key] = bom[f"K{r}"].value
        winner, conflict = select_price(group["members"])
        if (prices[key] != batch_price(winner, meta["pricingMode"])
                or (bom[f"F{r}"].value or "") != (winner.get("colorOrCode") or "")
                or conflict and not meta["holdQuote"]
                or not all(str(bom[f"{c}{r}"].value).startswith("=SUMIFS(") for c in "HIJ")):
            raise AssertionError(f"Invalid group at row {r}")
    detail = wb["单图明细BOM"]
    line = 4
    for drawing in meta["drawings"]:
        for i, row in enumerate(drawing["bomItems"]):
            if drawing["included"]:
                key = batch_material_key(row, drawing["itemKey"], i)
                if (detail[f"C{line}"].value != meta["groups"][key]["code"]
                        or f"MATCH(C{line}," not in str(detail[f"N{line}"].value)):
                    raise AssertionError(f"Invalid price reference at row {line}")
            line += 1
    params, is_set, hold = meta["params"], meta["isSetMode"], meta["holdQuote"]
    quote = wb["整套报价汇总"]
    r = meta["totalRow"]
    if hold and any(quote[f"{col}{r}"].value != "待核价" for col in ("NOP" if is_set else "NP")):
        raise AssertionError("Pending quotation must not display totals")
    material_total = labor_total = set_price = known_total = Decimal(0)
    drawings = []
    for item in meta["drawings"]:
        included = item["included"]
        per_set = item["qtyPerSet"] if is_set and included else 0
        qty = per_set * params["quantity"] if is_set else item["quantity"] if included else 0
        materials = Decimal(0)
        for row in item.get("bomItems", []):
            price = prices[batch_material_key(row)] if included else batch_price(row, meta["pricingMode"])
            materials += to_dec(row.get("cutQty", row.get("netQty"))) * to_dec(price)
        labor = sum((to_dec(row.get("points")) * to_dec(row.get("rate"))
                     for row in item.get("laborItems", [])), Decimal(0))
        cost = materials * (1 + params["materialLossRate"]) + labor * (1 + params["processingLossRate"])
        price = round2(cost / (1 - params["marginRate"]) * (1 + params["freightRate"]))
        item_hold = meta["holds"][item["itemKey"]]
        amount = None if item_hold else round2(price * qty)
        material_total += materials * qty
        labor_total += labor * qty
        if not item_hold:
            set_price += round2(price * per_set)
            known_total += amount
        drawings.append({
            "itemKey": item["itemKey"], "partNo": item["partNo"], "included": included,
            "qtyPerSet": item["qtyPerSet"], "orderQuantity": int(qty),
            "materialCost": materials, "laborCost": labor, "cost": cost, "holdQuote": item_hold,
            "unitPrice": None if item_hold else price, "totalPrice": amount,
        })
    total = None if hold else round2(set_price * params["quantity"]) if is_set else known_total
    result = {"unitPrice": set_price if is_set and not hold else None, "totalPrice": total,
              "totalWithExtra": None if hold else total + params["extraFee"], "totalMaterialCost": material_total,
              "totalLaborCost": labor_total, "hasHoldItems": hold, "knownSubtotal": known_total, "drawings": drawings}
    if report:
        print(f"VERIFY_BATCH_OK: sheets={wb.sheetnames}, drawings={len(drawings)}, total={result['totalWithExtra']}, media={len(media)}")
    return result


def verify_workbook(out_path: str, meta: dict[str, Any], *, report: bool = True) -> dict[str, Any] | None:
    """Read back the saved .xlsx, verify formulas, confidence tags, embedded media, and Decimal totals."""
    wb = openpyxl.load_workbook(out_path, data_only=False)
    p = meta["params"]
    ml_rate = p["materialLossRate"]
    pl_rate = p["processingLossRate"]
    margin = p["marginRate"]
    fr_rate = p["freightRate"]
    has_src_sheet = bool(meta.get("hasPriceSourcesSheet", True))
    src_meta = meta.get("priceSourceMeta", {})

    with zipfile.ZipFile(out_path, "r") as zf:
        media = sorted(n for n in zf.namelist() if n.startswith("xl/media/"))
        if len(media) != meta["expectedImages"]:
            raise AssertionError(f"Embedded media mismatch: expected {meta['expectedImages']}, got {len(media)}")
        for mname in media:
            im = Image.open(io.BytesIO(zf.read(mname)))
            if im.width <= 0 or im.height <= 0:
                raise AssertionError(f"Invalid embedded image dimensions in {mname}")
            if meta['mode'] == 'batch' and len(media) > 8 and (im.format != 'JPEG' or max(im.size) > 2000):
                raise AssertionError(f'Uncompressed project page: {mname}')

    def _assert_price_sources_sheet() -> None:
        if not has_src_sheet:
            return
        ws_src = wb["价格数据来源说明"]
        if src_meta.get("hasMaterials"):
            sum_r = src_meta["summaryFormulaRow"]
            val = str(ws_src.cell(sum_r, 1).value or "")
            if "SUMIF(" not in val:
                raise AssertionError(f"Missing live SUMIF C-grade risk formula on 价格数据来源说明!A{sum_r}")

    if meta["mode"] == "single":
        expected_sheets = ["单图BOM表", "成本分析与报价"]
        if has_src_sheet:
            expected_sheets.append("价格数据来源说明")
        if meta["expectedImages"]:
            expected_sheets.append("原始图纸")
        if wb.sheetnames != expected_sheets:
            raise AssertionError(f"Sheet mismatch: {wb.sheetnames} != {expected_sheets}")

        mat_sum = Decimal("0")
        for item in meta["bomItems"]:
            if meta["pricingMode"] == "ai_estimate" and item.get("unitPrice") is not None:
                q_val = item.get("cutQty", item.get("netQty"))
                if isinstance(q_val, (int, float)):
                    mat_sum += to_dec(q_val) * to_dec(item["unitPrice"])

        labor_sum = Decimal("0")
        for op in meta["laborItems"]:
            labor_sum += to_dec(op.get("points", 0)) * to_dec(op.get("rate", 0))

        c = mat_sum * (Decimal("1") + ml_rate) + labor_sum * (Decimal("1") + pl_rate)
        s = c / (Decimal("1") - margin)
        u = round2(s * (Decimal("1") + fr_rate))
        tot = round2(u * p["quantity"] + p["extraFee"])

        ws2 = wb["成本分析与报价"]
        refs = meta["quoteRefs"]
        if meta.get("holdQuote"):
            if any(ws2.cell(refs[key], 8).value != "待核价" for key in ("r_u", "r_t")):
                raise AssertionError("Pending quotation must not display totals")
        elif str(ws2.cell(refs["r_u"], 8).value) != f"=ROUND(H{refs['r_s']}+H{refs['r_f']}, 2)":
            raise AssertionError("Unit price formula mismatch on 成本分析与报价")

        for r in range(refs["mat_start_r"], refs["mat_end_r"] + 1):
            conf_v = str(ws2.cell(r, 11).value or "")
            if not (conf_v.startswith("A级") or conf_v.startswith("B级") or conf_v.startswith("C级")):
                raise AssertionError(f"Invalid confidence tag at 成本分析与报价!K{r}: {conf_v}")

        _assert_price_sources_sheet()
        totals = None if meta.get("holdQuote") else {"unitPrice": f"{u:.2f}", "totalPrice": f"{tot:.2f}"}
        if not report:
            return totals
        conf_str = f"A={src_meta.get('aCount', 0)},B={src_meta.get('bCount', 0)},C={src_meta.get('cCount', 0)}"
        print(
            f"VERIFY_SINGLE_OK: sheets={wb.sheetnames}, M={mat_sum:.4f}, P={labor_sum:.4f}, "
            f"C={c:.4f}, U={u:.2f}, Total={tot:.2f}, media={len(media)}, "
            f"conf=({conf_str}), laborTypes={src_meta.get('uniqueLaborCount', 0)}"
        )
        return totals

    _assert_price_sources_sheet()
    return verify_batch_workbook(wb, meta, media, report)


def main() -> int:
    parser = argparse.ArgumentParser(description="Build & verify harness BOM + quotation Excel from structured spec JSON.")
    parser.add_argument("--spec", required=True, help="Path to input JSON specification file.")
    parser.add_argument("--out", required=True, help="Path to output .xlsx file.")
    args = parser.parse_args()

    with open(args.spec, "r", encoding="utf-8") as fh:
        spec = json.load(fh)

    out_path = os.path.abspath(args.out)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)

    with tempfile.TemporaryDirectory(prefix="harness_quote_") as tmp_dir:
        mode = spec.get("mode", "single")
        if mode == "single":
            wb, meta = build_single_workbook(spec, tmp_dir)
        elif mode == "batch":
            wb, meta = build_batch_workbook(spec, tmp_dir)
        else:
            raise ValueError(f"Unsupported mode: {mode}")

        try:
            wb.save(out_path)
        except PermissionError:
            base, ext = os.path.splitext(out_path)
            fallback = f"{base}_new{ext}"
            wb.save(fallback)
            out_path = fallback
            print(f"WARN_FILE_LOCKED_SAVED_TO: {out_path}", file=sys.stderr)

        verify_workbook(out_path, meta)
        print(f"SAVED_OK: {out_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
