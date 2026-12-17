"""Material extraction and engineering review for the internal BOM API."""
import json
from decimal import Decimal
from typing import Literal

from pydantic import Field, ValidationError, field_validator

from . import pipeline

ModelKey = Literal['auto', 'gemini', 'gpt']
CriticModelKey = Literal['auto', 'same', 'gemini', 'gpt']
AnalysisDepth = Literal['deep', 'fast']


def resolve_models(model_key, depth, critic_key):
    if model_key == 'auto':
        try:
            channel = pipeline.load_channel('gemini')
        except pipeline.QuoteError as error:
            if error.status != 503:
                raise
            channel = pipeline.load_channel('gpt')
    else:
        channel = pipeline.load_channel(model_key)
    if depth == 'fast':
        return channel, None
    if critic_key == 'same':
        return channel, channel
    if critic_key != 'auto':
        return channel, channel if critic_key == channel.key else pipeline.load_channel(critic_key)
    try:
        return channel, pipeline.load_channel('gpt' if channel.key == 'gemini' else 'gemini')
    except pipeline.QuoteError as error:
        if error.status != 503:
            raise
        return channel, channel


class BomMaterial(pipeline.Fields):
    category: str
    spec: str
    brand: str
    colorOrCode: str
    unit: Literal['M', 'PCS', 'SET', 'G', 'ML']
    netQty: float = Field(ge=0, le=100000)
    cutQty: float = Field(ge=0, le=100000)
    customerSupplied: bool
    note: str
    drawingQty: str
    sourceTag: Literal['图纸BOM', '隐含辅料', '备选', '客供']
    style: Literal['normal', 'uv', 'warn', 'muted']


class BomDrawing(pipeline.Fields):
    title: str
    lengthMm: int | None = Field(gt=0, le=1000000)
    bomItems: list[BomMaterial] = Field(min_length=1, max_length=100)
    questions: list[str] = Field(max_length=50)
    techRequirements: list[str] = Field(max_length=50)
    manualReview: bool

    @field_validator('bomItems')
    @classmethod
    def check_usage(cls, items):
        return pipeline.Drawing.check_usage(items)


class BomCritiqueFinding(pipeline.RevisionFields):
    severity: Literal['blocker', 'warning', 'info']
    targetType: Literal['drawing', 'material']
    targetIndex: int | None
    category: str = Field(min_length=1)
    issue: str = Field(min_length=1)
    evidence: str
    suggestion: str
    suggestedQty: float | None = Field(ge=0, le=100000)


class BomAuditReview(pipeline.Fields):
    overallVerdict: Literal['pass', 'needs_review', 'high_risk']
    summary: str
    findings: list[BomCritiqueFinding] = Field(max_length=40)


def extract_bom(pages, text, channel, reasoning_effort='high', cancel_event=None):
    instructions = f"""你是线束拆图工程师，请只输出符合结构约束的纯 BOM。
{pipeline.AUDIT}
提取图纸物料清单、隐含辅料、成品长度、技术要求和工程疑点。保留图纸规格、
品牌、颜色或编号及原始数量。明确区分客供与替代件，未选用的替代件用量为零。
净用量不得超过含余量用量。仅根据图纸证据与补充说明填写，无法判断时提出待确认问题。
不抽取工序、不估算价格、不计算总价。对外文案使用物料名称和图号描述问题。"""
    output = pipeline.call_model_json(
        channel, reasoning_effort, instructions, f'补充说明：{text or "无"}',
        pipeline.encode_pages(pages), BomDrawing.model_json_schema(), schema_name='harness_bom',
        cancel_event=cancel_event,
    )
    try:
        return BomDrawing.model_validate_json(output)
    except ValidationError:
        raise pipeline.QuoteError('模型未返回有效的 BOM，请检查图纸或稍后重新提交。', 502) from None


def normalize_bom_items(drawing):
    items = []
    for material in drawing.bomItems:
        item = material.model_dump()
        if item['customerSupplied'] or item['sourceTag'] == '客供':
            item.update(customerSupplied=True, sourceTag='客供', style='muted')
        elif item['cutQty'] == 0 and item['sourceTag'] == '备选':
            item['style'] = 'muted'
        item.update(isMainMaterial=item['cutQty'] > 0, auditStatus='not_reviewed', auditSeverity=None)
        items.append(item)
    return items


def audit_bom(pages, drawing, bom_items, text, channel, reasoning_effort='high', cancel_event=None):
    instructions = f"""你是独立的线束图纸复核工程师。对照原始图页与初版 BOM 提出工程发现。
{pipeline.AUDIT}
检查漏列隐含辅料（焊锡丝、UV胶、热缩管、标签和包材）、重复计数、备选或客供误算、
规格、UL、AWG 或端子冲突、图文不一致、净用量与余量合理性。不评估价格或加工工序。
物料发现通过结构化 targetIndex 关联 BOM 中的行，从 0 开始。不要在任何对外文案中
显示从 0 开始的索引或内部字段名。只报告有图纸证据的发现，不改写初版 BOM。"""
    source = drawing.model_dump()
    source['bomItems'] = bom_items
    user_text = f'补充说明：{text or "无"}\n初版 BOM：{json.dumps(source, ensure_ascii=False)}'
    output = pipeline.call_model_json(
        channel, reasoning_effort, instructions, user_text, pipeline.encode_pages(pages),
        BomAuditReview.model_json_schema(), schema_name='harness_bom_audit', cancel_event=cancel_event,
    )
    try:
        return BomAuditReview.model_validate_json(output)
    except ValidationError:
        raise pipeline.QuoteError('模型未返回有效的 BOM 复核结果，请稍后重试。', 502) from None


def build_bom_result(drawing, text, model_label, reasoning_effort, analysis_depth,
                     critic_model_label=None, audit_review=None, audit_error=None):
    result = drawing.model_dump()
    items = normalize_bom_items(drawing)
    questions = list(dict.fromkeys(result['questions']))
    findings = []
    verdict = 'pass'
    if audit_review is not None:
        verdict = audit_review.overallVerdict
        for item in items:
            item['auditStatus'] = 'pass'
        for finding in audit_review.findings:
            entry = finding.model_dump()
            index = finding.targetIndex
            if finding.targetType == 'material' and index is not None and 0 <= index < len(items):
                item = items[index]
                severity = pipeline.AUDIT_SEVERITY[finding.severity]
                if severity > pipeline.AUDIT_SEVERITY.get(item['auditSeverity'], 0):
                    item.update(auditStatus='needs_review', auditSeverity=finding.severity)
            else:
                entry['targetIndex'] = None
            findings.append(entry)
            if finding.severity == 'blocker':
                verdict = 'high_risk'
                questions.append(pipeline.blocker_question_text(entry))
    manual_review = bool(result['manualReview'] or questions or audit_error or verdict != 'pass'
                         or any(finding['severity'] == 'warning' for finding in findings))
    if manual_review and verdict == 'pass':
        verdict = 'needs_review'
    status = 'failed' if audit_error else 'completed' if audit_review else 'skipped'
    result.update(bomItems=items, notes=text, modelLabel=model_label, reasoningEffort=reasoning_effort,
                  analysisDepth=analysis_depth, criticModelLabel=critic_model_label,
                  questions=list(dict.fromkeys(questions)), auditFindings=findings, manualReview=manual_review,
                  audit={'status': status, 'overallVerdict': verdict,
                         'summary': audit_error or (audit_review.summary if audit_review else None)})
    return result


def round_qty(value):
    rounded = round(value, 6)
    return int(rounded) if rounded == rounded.to_integral_value() else float(rounded)


def compile_bom_project(project, items, results):
    materials = {}
    questions, findings = [], []
    verdicts = {'pass': 0, 'needs_review': 1, 'high_risk': 2}
    verdict = 'pass'
    set_mode = project['quantity_mode'] == 'set'
    for item in items:
        job_id = item['id']
        if not item['included'] or job_id not in results:
            continue
        result = results[job_id]
        part_no = item['part_no']
        item_key = f"P{item['item_order']:02}"
        per_set = item['qty_per_set']
        quantity = pipeline.project_order_quantity(project, item)
        questions.extend(f'{item_key} {part_no}：{question}' for question in result['questions'])
        findings.extend({**finding, 'jobId': job_id, 'partNo': part_no, 'itemKey': item_key}
                        for finding in result['auditFindings'])
        verdict = max(verdict, result['audit']['overallVerdict'], key=verdicts.__getitem__)
        for material in result['bomItems']:
            key = pipeline.project_material_key(material)
            if key not in materials:
                fields = ('category', 'spec', 'brand', 'colorOrCode', 'unit', 'customerSupplied', 'sourceTag', 'style')
                materials[key] = {
                    **{field: material[field] for field in fields},
                    'materialCode': f'M{len(materials) + 1:02}', 'materialKey': key,
                    'setNetQty': Decimal(0), 'setCutQty': Decimal(0), 'orderNetQty': Decimal(0), 'orderCutQty': Decimal(0),
                    'jobIds': [], 'partNos': [], 'breakdown': [],
                }
            aggregate = materials[key]
            net, cut = Decimal(str(material['netQty'])), Decimal(str(material['cutQty']))
            aggregate['setNetQty'] += net * per_set
            aggregate['setCutQty'] += cut * per_set
            aggregate['orderNetQty'] += net * quantity
            aggregate['orderCutQty'] += cut * quantity
            if job_id not in aggregate['jobIds']:
                aggregate['jobIds'].append(job_id)
            if part_no not in aggregate['partNos']:
                aggregate['partNos'].append(part_no)
            aggregate['breakdown'].append({
                'jobId': job_id, 'partNo': part_no, 'itemKey': item_key, 'qtyPerSet': per_set, 'quantity': quantity,
                'netQty': round_qty(net), 'cutQty': round_qty(cut),
            })
    failed = sum(item['status'] == 'failed' for item in items)
    if any(item['included'] and item['status'] != 'completed' for item in items) and verdict == 'pass':
        verdict = 'needs_review'
    for row in materials.values():
        row['itemCount'] = len(row['jobIds'])
        for field in ('setNetQty', 'setCutQty', 'orderNetQty', 'orderCutQty'):
            row[field] = None if field.startswith('set') and not set_mode else round_qty(row[field])
    return {'aggregatedBom': list(materials.values()), 'questions': list(dict.fromkeys(questions)),
            'auditFindings': findings, 'manualReview': verdict != 'pass', 'overallVerdict': verdict,
            'itemCount': len(items), 'completedCount': len(results), 'failedCount': failed,
            'includedCount': sum(bool(item['included']) for item in items), 'materialCount': len(materials)}
