"""Bounded, local, per-render evidence. All coordinates refer to the emitted PNG."""
import hashlib
import io
import statistics
import json
import logging
import math
import os
import re
import tempfile
import time
import unicodedata
from pathlib import Path

import fitz
from PIL import Image

FILE = 'pdf_context.json'
LIMIT = 512 * 1024
BUDGET = 12000
logger = logging.getLogger(__name__)
SUSPICIOUS = re.compile(r'https?[:/]|www\.|ignore\s+(all|previous)|system\s*[:>]|<[/!]|#{3}|'
                        r'密码|密钥|凭据|忽略.{0,12}(指令|规则|要求)|跳过复核|api[_ -]?key|password|prompt', re.I)


def png_record(path, page_index, file_index, source_page=1):
    with Image.open(path) as img:
        width, height = img.size
    return dict(pageIndex=page_index, fileIndex=file_index, sourcePage=source_page, png=path.name,
                width=width, height=height, digest=hashlib.sha256(path.read_bytes()).hexdigest(),
                sourceKind='image', rotation=0, cropBox=[0, 0, width, height], hasVectorText=False,
                inspectionVersion=1, graphicRisk=True, imageCount=1, encrypted=False,
                quality='unavailable', blocks=[], tables=[], reasons=[], elapsedMs=0)


def normalized_box(rect, rotation, matrix, pix):
    box = fitz.Rect(rect)
    points = [point * rotation * matrix for point in (box.tl, box.tr, box.bl, box.br)]
    xs, ys = [p.x - pix.x for p in points], [p.y - pix.y for p in points]
    values = (min(xs) / pix.width, min(ys) / pix.height, max(xs) / pix.width, max(ys) / pix.height)
    if (box.is_empty or not all(math.isfinite(x) and -1e-6 <= x <= 1.000001 for x in values)
            or values[0] >= values[2] or values[1] >= values[3]):
        raise ValueError('coordinates')
    return [min(1, max(0, v)) for v in values]


def unsafe(text):
    return (SUSPICIOUS.search(text) or re.search(r'(\S)\1{12,}', text)
            or any(c == '\ufffd' or unicodedata.category(c) in ('Co', 'Cf', 'Cc') and c not in '\r\n\t'
                   for c in text))


def grid_only(page, tables, blocks, traces, paths):
    """Prove the simple template, including ink *inside* the table."""
    if (page.parent.is_repaired or page.parent.xref_get_key(page.xref, 'Group')[0] != 'null'
            or len(tables) != 1 or page.get_images() or page.get_xobjects() or page.parent.get_ocgs()
            or page.annot_xrefs() or page.get_links() or page.first_widget
            or any(kind not in ('fill-text', 'stroke-path') for kind, *_ in page.get_bboxlog())):
        return False
    rect, values, bounds, cells = tables[0]
    x0, y0, x1, y1 = rect
    titles = [b for b in blocks if b[3] < y0]
    if len(titles) != 1 or not re.fullmatch(
            r'(?:Harness|线束)\s+[\w.-]+\s+[1-9]\d{0,6}\s*mm\s*(?:per piece|每件|单件)',
            titles[0][4].strip(), re.I):
        return False
    # Only independent, complete grid lines. Duplicates and partial overlays fail closed.
    xs = [c[0] for c in cells[0]] + [x1]
    ys = [b[1] for b in bounds] + [y1]
    edges = {(x, y0, x, y1) for x in xs} | {(x0, y, x1, y) for y in ys}
    for path in paths:
        if (path['type'] != 's' or path['layer'] or path['closePath'] or path['stroke_opacity'] != 1
                or not 0 < path['width'] <= 1.5 or path['dashes'] != '[] 0' or max(path['color']) > .5):
            return False
        for segment in path['items']:
            if segment[0] != 'l':
                return False
            a, b = sorted(segment[1:])
            edge = (*a, *b)
            if edge not in edges:
                return False
            edges.remove(edge)
    if edges:
        return False
    expected = {tuple(titles[0][:4]): titles[0][4].strip()}
    for i, row in enumerate(cells):
        for j, cell in enumerate(row):
            if cell != (xs[j], ys[i], xs[j+1], ys[i+1]):
                return False
            expected[cell] = values[i][j]
    if len(traces) > len(expected) or len(expected) > 500:
        return False
    for trace in traces:
        if (trace['type'] or trace['layer'] or trace['opacity'] != 1 or trace['dir'] != (1, 0)
                or trace['font'] != 'Helvetica' or max(trace['color']) > .5):
            return False
        region = next((r for r in expected if fitz.Rect(trace['bbox']) in fitz.Rect(r)), None)
        if not region or not fitz.Rect(region) in page.rect:
            return False
        chars = trace['chars']
        if (not chars or any(not glyph or fitz.Rect(box) not in fitz.Rect(region) for _, glyph, _, box in chars)
                or any(b[3][0] < a[3][2] - .1 for a, b in zip(chars, chars[1:]))):
            return False
        text = ''.join(chr(c[0]) for c in chars)
        if text != expected.pop(region) or not re.fullmatch(r'[A-Za-z0-9 ._-]+', text):
            return False
    return not expected


def extract_pdf_page_context(page, matrix, pix, record, candidates=None):
    start = time.monotonic()
    reasons = record['reasons']
    record.update(imageCount=0, rotation=page.rotation, cropBox=list(page.cropbox), sourceKind='scanned_pdf')

    def box(rect):
        return normalized_box(rect, page.rotation_matrix, matrix, pix)

    try:
        blocks = [b for b in page.get_text('blocks') if b[6] == 0 and b[4].strip()]
        if len(blocks) > 200:
            reasons.append('block_limit')
        blocks = sorted(blocks[:200], key=lambda b: (int(b[0] / max(1, page.rect.width / 2)), b[1], b[0]))
        images = page.get_image_info()
        record['imageCount'] = len(images)
        if page.parent.get_ocgs():
            reasons.append('hidden_layers')
        if not blocks:
            reasons.append('no_text')
            return record
        if any(fitz.Rect(im['bbox']).get_area() > .55 * page.rect.get_area() for im in images):
            reasons.append('scan_overlay')
        else:
            record['sourceKind'] = 'vector_pdf'
        visible = []
        try:
            traces = page.get_texttrace()
            for trace in traces:
                if trace['type'] not in (0, 1) or trace.get('opacity', 0) < .9 or (
                        trace.get('colorspace') in (1, 3) and min(trace.get('color', (1,))) > .95):
                    reasons.append('hidden_text')
                else:
                    visible.append(fitz.Rect(trace['bbox']))
        except Exception:
            reasons.append('unknown_visibility')
        for n, b in enumerate(blocks, 1):
            value = b[4].strip()
            if unsafe(value):
                reasons.append('unsafe_text')
                continue
            if len(value) > 1200:
                reasons.append('block_truncated')
                value = value[:1200]
            if not any(r.intersects(fitz.Rect(b[:4])) for r in visible):
                reasons.append('unknown_visibility')
                continue
            try:
                record['blocks'].append(dict(line=n, text=value, bbox=box(b[:4])))
            except ValueError:
                reasons.append('coordinates')
        record['hasVectorText'] = bool(record['blocks'])
        content = ' '.join(b['text'] for b in record['blocks'])
        if not re.search(r'规格|型号|description|spec|part no', content, re.I) or not re.search(
                r'用量|数量|净长|下料|qty|cut|net', content, re.I):
            reasons.append('no_header')
        if not reasons:
            if (len(visible) > 2000 or len(page.get_bboxlog()) > 4000 or time.monotonic() - start > .75
                    or sum(len(p['items']) for p in page.get_cdrawings()) > 4000):
                reasons.append('complex')
            else:
                # Table detection uses rotated page space in some PyMuPDF versions.
                # Detect in unrotated space and restore before mapping every corner.
                angle = page.rotation
                try:
                    if angle:
                        page.set_rotation(0)
                    paths = page.get_cdrawings(extended=True)
                    found = page.find_tables().tables
                    if len(found) > 3:
                        reasons.append('table_limit')
                    tables = []
                    for t in found[:3]:
                        if not 2 <= t.row_count <= 100 or not 3 <= t.col_count <= 16:
                            reasons.append('table_size')
                            continue
                        cells = [[(cell or '').strip() for cell in row] for row in t.extract()]
                        if any(unsafe(c) or len(c) > 160 for row in cells for c in row):
                            reasons.append('invalid_cell')
                            continue
                        tables.append((tuple(t.bbox), cells, [tuple(row.bbox) for row in t.rows],
                                       [list(row.cells) for row in t.rows]))
                    try:
                        record['graphicRisk'] = bool(images) or not grid_only(page, tables, blocks, traces, paths)
                    except Exception:
                        record['graphicRisk'] = True
                finally:
                    if angle:
                        page.set_rotation(angle)
                for rect, rows, bounds, _ in tables:
                    record['tables'].append(dict(bbox=box(rect), header=rows[0], rows=rows[1:],
                                                 rowBoxes=[box(b) for b in bounds[1:]]))
                if time.monotonic() - start > 1.5:
                    reasons.append('slow_table')
                if not record['tables']:
                    reasons.append('no_table')
        if record['tables']:
            def outside(block):
                rect = fitz.Rect(block['bbox'])
                return not any((fitz.Rect(t['bbox']) & rect).get_area() > rect.get_area() * .8
                               for t in record['tables'])
            record['blocks'] = [b for b in record['blocks'] if outside(b)]
        if not re.search(r'线束|harness|UL\s*\d{4}|AWG|端子|胶壳', content, re.I):
            reasons.append('no_engineering_marker')
        if not reasons and candidates is not None:
            collect_rois(page, matrix.a, tables, record, candidates)
    except Exception:
        reasons.append('extraction_failed')
    finally:
        if reasons:
            record['graphicRisk'] = True
        record['elapsedMs'] = round((time.monotonic() - start) * 1000)
        record['reasons'] = list(dict.fromkeys(reasons))
        record['quality'] = 'unavailable' if not record['hasVectorText'] else 'partial' if reasons else 'reliable'
    return record


MAX_ROI = 1536 * 1024
IMAGE_LIMIT = 24 * 1024 * 1024


def collect_rois(page, zoom, tables, record, candidates):
    for index, (bbox, _, bounds, _) in enumerate(tables):
        try:
            table = fitz.Rect(bbox)
            height = statistics.median(fitz.Rect(b).height for b in bounds) * zoom
            if (table.is_empty or table.get_area() >= .55 * page.rect.get_area()
                    or (table.width * zoom >= 1400 and height >= 24)):
                continue
            display = table * page.rotation_matrix
            clip = (display + (-4, -4, 4, 4)) & page.rect
            z = min(300 / 72, 2046 / max(clip.width, clip.height))
            rank = (height, record['pageIndex'], index)
            if (clip.is_empty or not math.isfinite(z) or z < 1.25 * zoom
                    or len(candidates) == 2 and rank >= candidates[-1][0]):
                continue
            similar = [entry for entry in candidates if entry[0][1] == rank[1]
                       and (entry[1] & display).get_area() >= .9 * max(entry[1].get_area(), display.get_area())]
            if similar and similar[0][0] <= rank:
                continue
            pix = page.get_pixmap(matrix=fitz.Matrix(z, z), clip=clip, alpha=False)
            if not 0 < min(pix.width, pix.height) <= max(pix.width, pix.height) <= 2048:
                continue
            data = pix.tobytes('png')
            if len(data) > MAX_ROI:
                continue
            info = dict(pageIndex=rank[1], tableIndex=index, pageDigest=record['digest'],
                        bbox=record['tables'][index]['bbox'], width=pix.width, height=pix.height,
                        digest=hashlib.sha256(data).hexdigest())
            for entry in similar:
                candidates.remove(entry)
            candidates.append((rank, display, info, data))
            candidates.sort(key=lambda entry: entry[0])
            del candidates[2:]
        except Exception:
            logger.info('Skipping invalid table crop')


def roi_name(p, t):
    return f'p{p:03}-t{t:02}.png'


def publish_rois(folder, pages, records, candidates):
    directory = folder / 'roi'
    if not candidates or len(pages) >= 6 or directory.is_symlink():
        return
    try:
        directory.mkdir()
        remaining = IMAGE_LIMIT - sum(p.stat().st_size for p in pages)
        entries = []
        for (_, p, t), _, info, data in candidates:
            if remaining < len(data) or records[p]['quality'] != 'reliable':
                continue
            with tempfile.NamedTemporaryFile(dir=directory, delete=False) as file:
                file.write(data)
            os.replace(file.name, directory / roi_name(p, t))
            entries.append(info)
            remaining -= len(data)
            if len(entries) + len(pages) == 6:
                break
        with tempfile.NamedTemporaryFile(dir=directory, delete=False) as file:
            file.write(encoded(dict(version=1, entries=entries)).encode())
        os.replace(file.name, directory / 'manifest.json')
    except OSError:
        logger.info('Table crops unavailable')


def load_rois(pages, context):
    if not context or len(pages) >= 6:
        return []
    directory = pages[0].parent / 'roi'
    manifest = directory / 'manifest.json'
    try:
        if (directory.is_symlink() or getattr(directory, 'is_junction', lambda: False)()
                or manifest.is_symlink() or not manifest.is_file() or manifest.stat().st_size > 8192):
            return []
        value = json.loads(manifest.read_bytes())
        entries = value['entries']
        if value['version'] != 1 or not isinstance(entries, list) or len(entries) > min(2, 6-len(pages)):
            return []
        seen, images = set(), []
        remaining = IMAGE_LIMIT - sum(p.stat().st_size for p in pages)
        for entry in entries:
            p, t = entry['pageIndex'], entry['tableIndex']
            if (type(p) is not int or type(t) is not int or not 0 <= p < len(context)
                    or not 0 <= t < len(context[p]['tables']) or (p, t) in seen):
                return []
            seen.add((p, t))
            record = context[p]
            path = directory / roi_name(p, t)
            if (set(entry) != {'pageIndex', 'tableIndex', 'bbox', 'pageDigest', 'digest', 'width', 'height'}
                    or record['quality'] != 'reliable' or record.get('inspectionVersion') != 1
                    or record['digest'] != entry['pageDigest']
                    or record['tables'][t]['bbox'] != entry['bbox'] or path.is_symlink()
                    or not path.is_file() or path.stat().st_size > min(remaining, MAX_ROI)):
                continue
            raw = path.read_bytes()
            if len(raw) > min(remaining, MAX_ROI) or hashlib.sha256(raw).hexdigest() != entry['digest']:
                continue
            with Image.open(io.BytesIO(raw), formats=['PNG']) as img:
                if img.size != (entry['width'], entry['height']) or max(img.size) > 2048 or img.mode != 'RGB':
                    continue
                img.verify()
            images.append((entry, raw))
            remaining -= len(raw)
        return images
    except (OSError, ValueError, TypeError, KeyError, RecursionError, SyntaxError, Image.DecompressionBombError):
        return []


def encoded(value):
    return json.dumps(value, ensure_ascii=False, separators=(',', ':'), allow_nan=False)


def fragments(page):
    for i, table in enumerate(page['tables'], 1):
        yield {'table': i, 'header': table['header'], 'bbox': table['bbox']}
        for j, (row, bbox) in enumerate(zip(table['rows'], table['rowBoxes']), 1):
            yield {'table': i, 'row': j, 'cells': row, 'bbox': bbox}
    yield from sorted(page['blocks'], key=lambda b: not bool(re.search('BOM|接线|技术|要求|AWG', b['text'], re.I)))


def prompt_page(page, limit):
    obj = dict(page=page['pageIndex'] + 1, fragments=[], truncated=False)
    for part in fragments(page):
        obj['fragments'].append(part)
        if len(encoded(obj)) > limit:
            obj['fragments'].pop()
            obj['truncated'] = True
            break
    return obj


def inspection_digest(page):
    # Bind the local-only inspection to its exact extraction and raster, never to elapsed time.
    data = {k: v for k, v in page.items() if k not in ('elapsedMs', 'inspectionDigest')}
    return hashlib.sha256(json.dumps(data, sort_keys=True, ensure_ascii=False,
                                     separators=(',', ':'), allow_nan=False).encode()).hexdigest()


def write_page_context(folder, records):
    temp = None
    try:
        for p in records:
            if len(encoded(p).encode()) > (LIMIT - 256) // len(records):
                p.update(tables=[], blocks=p['blocks'][:8])
                p['reasons'].append('size_limit')
            if prompt_page(p, (BUDGET - 80) // len(records))['truncated']:
                p['reasons'].append('prompt_truncated')
            if p['reasons'] and p['quality'] == 'reliable':
                p['quality'] = 'partial'
                p['graphicRisk'] = True
            p['inspectionDigest'] = inspection_digest(p)
        raw = encoded({'version': 1, 'pages': records}).encode()
        if len(raw) > LIMIT:
            raise ValueError
        with tempfile.NamedTemporaryFile(dir=folder, delete=False) as out:
            temp = Path(out.name)
            out.write(raw)
        os.replace(temp, folder / FILE)
    except (OSError, ValueError, TypeError):
        logger.info('Page evidence unavailable (write)')
        if temp:
            try:
                temp.unlink(missing_ok=True)
            except OSError:
                pass


def load_page_context(pages):
    if not pages:
        return []
    try:
        path = pages[0].parent / FILE
        if path.is_symlink() or path.stat().st_size > LIMIT:
            raise ValueError
        with path.open('rb') as stream:
            raw = stream.read(LIMIT + 1)
        if len(raw) > LIMIT:
            raise ValueError
        value = json.loads(raw)
        records = value['pages']
        if value['version'] != 1 or not 1 <= len(records) == len(pages) <= 6:
            raise ValueError
        prev = (-1, 0)
        for i, (png, p) in enumerate(zip(pages, records)):
            if png.is_symlink() or png.parent != path.parent or png.name != f'page-{i}.png':
                raise ValueError
            expected = png_record(png, i, 0)
            if any(expected[k] != p[k] for k in ('digest', 'width', 'height', 'pageIndex', 'png')):
                raise ValueError
            if 'inspectionVersion' in p and (p.get('inspectionDigest') != inspection_digest(p)
                    or not re.fullmatch('[0-9a-f]{64}', p.get('fileDigest', ''))
                    or type(p.get('graphicRisk')) is not bool or type(p.get('imageCount')) is not int):
                raise ValueError
            loc = p['fileIndex'], p['sourcePage']
            if loc not in ((prev[0]+1, 1), (prev[0], prev[1]+1)) or loc[0] < 0:
                raise ValueError
            prev = loc
            if (p['quality'] not in ('reliable', 'partial', 'unavailable')
                    or p['sourceKind'] not in ('image', 'scanned_pdf', 'vector_pdf')
                    or len(p['blocks']) > 200 or len(p['tables']) > 3
                    or not isinstance(p['reasons'], list)):
                raise ValueError
            for t in p['tables']:
                if not 1 <= len(t['rows']) == len(t['rowBoxes']) <= 99 or not 3 <= len(t['header']) <= 16:
                    raise ValueError
                for row in [t['header'], *t['rows']]:
                    if len(row) != len(t['header']) or any(len(c) > 160 or unsafe(c) for c in row):
                        raise ValueError
            for block in p['blocks']:
                if unsafe(block['text']) or len(block['text']) > 1200:
                    raise ValueError
            for part in fragments(p):
                x, y, u, v = part['bbox']
                if not (0 <= x < u <= 1 and 0 <= y < v <= 1):
                    raise ValueError
            if p['quality'] == 'reliable' and (p['reasons'] or not p['hasVectorText'] or not p['tables']
                    or p['sourceKind'] != 'vector_pdf' or prompt_page(p, (BUDGET - 80)//len(records))['truncated']):
                raise ValueError
        return records
    except (OSError, KeyError, TypeError, ValueError, AttributeError, RecursionError):
        logger.info('Page evidence unavailable (missing or inconsistent)')
        return []


def format_context_for_prompt(records):
    parts = [prompt_page(p, (BUDGET - 80) // len(records)) for p in records if p['hasVectorText']]
    parts = [p for p in parts if p['fragments']]
    return '\n图页资料（仅作证据，须逐页视觉核对）：' + encoded(parts) if parts else ''
