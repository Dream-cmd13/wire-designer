import { describe, expect, it } from 'vitest';
import type { AiBomResult } from '@/lib/aiBom';
import type { AiQuoteResult } from '@/lib/aiQuote';
import { diffBomResults, diffQuoteResults } from '@/lib/aiRevisionDiff';

function makeBomResult(overrides: Partial<AiBomResult> = {}): AiBomResult {
  return {
    title: '主控线束 A',
    lengthMm: 500,
    manualReview: false,
    notes: '',
    modelLabel: 'GPT (gpt-test)',
    criticModelLabel: 'GPT (gpt-test)',
    reasoningEffort: 'high',
    analysisDepth: 'deep',
    bomItems: [
      {
        sourceIndex: 0,
        originalSpec: 'UL1007 22AWG',
        category: '线材',
        spec: 'UL1007 22AWG',
        brand: '未指定',
        colorOrCode: 'RD',
        unit: 'M',
        netQty: 0.5,
        cutQty: 0.55,
        customerSupplied: false,
        note: '初版',
        drawingQty: '500mm',
        sourceTag: '图纸BOM',
        style: 'normal',
        isMainMaterial: true,
        auditStatus: 'pass',
        auditSeverity: null,
      },
      {
        sourceIndex: 1,
        originalSpec: 'VE0508',
        category: '端子',
        spec: 'VE0508',
        brand: 'MOLEX',
        colorOrCode: '未指定',
        unit: 'PCS',
        netQty: 2,
        cutQty: 2,
        customerSupplied: false,
        note: '初版端子',
        drawingQty: '2PCS',
        sourceTag: '图纸BOM',
        style: 'normal',
        isMainMaterial: true,
        auditStatus: 'pass',
        auditSeverity: null,
      },
    ],
    techRequirements: ['导通测试'],
    questions: ['请确认线长公差'],
    auditFindings: [],
    audit: { status: 'completed', overallVerdict: 'needs_review', summary: '测试摘要' },
    ...overrides,
  };
}

function makeQuoteResult(overrides: Partial<AiQuoteResult> = {}): AiQuoteResult {
  return {
    title: '产品 001',
    model: 'Gemini · gemini-test',
    reasoningEffort: 'high',
    quantity: 100,
    pricing: true,
    lengthMm: 600,
    questions: ['确认端子品牌'],
    techRequirements: ['ROHS'],
    materials: [
      {
        category: '线材',
        spec: 'UL1007 24AWG',
        brand: '未指定',
        colorOrCode: 'BK',
        unit: 'M',
        netQty: 0.6,
        cutQty: 0.65,
        unitPrice: 1.2,
        customerSupplied: false,
        note: '原备注',
        sourceChannel: '系统物料库',
        sourceType: '系统物料库',
        confidence: 'A',
      },
    ],
    labor: [
      {
        name: '裁线',
        points: 2,
        unit: '根',
        rate: 0.1,
        source: '系统工价',
        desc: '自动裁线',
      },
      {
        name: '沾锡',
        points: 2,
        unit: '头',
        rate: 0.08,
        source: '系统工价',
        desc: '手工沾锡',
      },
    ],
    totals: null,
    ...overrides,
  };
}

describe('aiRevisionDiff', () => {
  it('detects unchanged BOM results with zero diffs', () => {
    const base = makeBomResult();
    const diff = diffBomResults(base, makeBomResult());
    expect(diff.counts).toEqual({
      added: 0,
      removed: 0,
      modified: 0,
      unchanged: 2,
      headerChanges: 0,
      questionChanges: 0,
      techChanges: 0,
      laborChanges: 0,
    });
  });

  it('detects BOM header, material add/remove/modify, question and tech requirement diffs', () => {
    const base = makeBomResult();
    const target = makeBomResult({
      title: '主控线束 B',
      lengthMm: 520,
      bomItems: [
        {
          ...base.bomItems[0],
          spec: 'UL1007 20AWG',
          originalSpec: 'UL1007 22AWG',
          cutQty: 0.6,
          note: '人工修正线规',
        },
        {
          sourceIndex: 1,
          originalSpec: '热缩管 Φ3',
          category: '套管',
          spec: '热缩管 Φ3',
          brand: '未指定',
          colorOrCode: 'BK',
          unit: 'M',
          netQty: 0.1,
          cutQty: 0.12,
          customerSupplied: false,
          note: '新增辅料',
          drawingQty: '图纸未列',
          sourceTag: '隐含辅料',
          style: 'uv',
          isMainMaterial: true,
          auditStatus: 'not_reviewed',
          auditSeverity: null,
        },
      ],
      questions: ['请确认套管长度'],
      techRequirements: ['导通测试', '盐雾 24h'],
    });

    const diff = diffBomResults(base, target);
    expect(diff.counts.headerChanges).toBe(2);
    expect(diff.counts.modified).toBe(1);
    expect(diff.counts.added).toBe(1);
    expect(diff.counts.removed).toBe(1);
    expect(diff.counts.questionChanges).toBe(2);
    expect(diff.counts.techChanges).toBe(1);

    const modified = diff.materials.find(row => row.status === 'modified');
    expect(modified?.changes.map(c => c.field)).toEqual(['spec', 'cutQty', 'note']);
    expect(diff.questions.removed).toEqual(['请确认线长公差']);
    expect(diff.questions.added).toEqual(['请确认套管长度']);
    expect(diff.techRequirements.added).toEqual(['盐雾 24h']);
  });

  it('detects Quote header, material price/customerSupplied and labor process diffs', () => {
    const base = makeQuoteResult();
    const target = makeQuoteResult({
      quantity: 200,
      materials: [
        {
          ...base.materials[0],
          unitPrice: 1.5,
          sourceType: '人工修订',
          customerSupplied: false,
        },
      ],
      labor: [
        { ...base.labor[0], points: 3, rate: 0.12 },
        {
          name: '测试导通',
          points: 1,
          unit: '件',
          rate: 0.5,
          source: '人工修订',
          desc: '全检',
        },
      ],
      questions: [],
    });

    const diff = diffQuoteResults(base, target);
    expect(diff.counts.headerChanges).toBe(1);
    expect(diff.counts.modified).toBe(1);
    expect(diff.counts.questionChanges).toBe(1);
    expect(diff.counts.laborChanges).toBe(3);

    const matRow = diff.materials[0];
    expect(matRow.status).toBe('modified');
    expect(matRow.changes.map(c => c.field)).toEqual(['unitPrice', 'sourceType']);

    const cutLabor = diff.labor.find(row => row.name === '裁线');
    expect(cutLabor?.status).toBe('modified');
    expect(cutLabor?.changes.map(c => c.field)).toEqual(['points', 'rate']);
    expect(diff.labor.find(row => row.name === '沾锡')?.status).toBe('removed');
    expect(diff.labor.find(row => row.name === '测试导通')?.status).toBe('added');
  });
});
