import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import Decimal from 'decimal.js';
import XLSX from 'xlsx';

XLSX.set_fs(fs);

const COLOR_ALIAS = {
  红: '红色',
  红色: '红色',
  黑: '黑色',
  黑色: '黑色',
  白: '白色',
  白色: '白色',
  绿: '绿色',
  绿色: '绿色',
  蓝: '蓝色',
  蓝色: '蓝色',
  黄: '黄色',
  黄色: '黄色',
  棕: '棕色',
  棕色: '棕色',
  灰: '灰色',
  灰色: '灰色',
  橙: '橙色',
  橙色: '橙色',
  紫: '紫色',
  紫色: '紫色',
  金: '金色',
  金色: '金色',
  粉: '粉色',
  粉色: '粉色',
  黄绿: '黄绿色',
  黄注绿: '黄注绿',
};

const PRICE_PATTERN = /^\d{1,9}(\.\d{1,6})?$/;

function deterministicUuid(seed) {
  const hex = crypto.createHash('sha256').update(seed).digest('hex').slice(0, 32).split('');
  hex[12] = '4';
  hex[16] = ((parseInt(hex[16], 16) & 0x3) | 0x8).toString(16);
  return `${hex.slice(0, 8).join('')}-${hex.slice(8, 12).join('')}-${hex.slice(12, 16).join('')}-${hex.slice(16, 20).join('')}-${hex.slice(20, 32).join('')}`;
}

function normalizePrice(rawCell) {
  if (rawCell === null || rawCell === undefined) return null;
  if (typeof rawCell === 'number') {
    if (!Number.isFinite(rawCell) || rawCell <= 0) return null;
    const text = String(rawCell);
    if (PRICE_PATTERN.test(text)) return text;
    try {
      const fixed = new Decimal(rawCell.toPrecision(12)).toFixed();
      return PRICE_PATTERN.test(fixed) ? fixed : null;
    } catch {
      return null;
    }
  }
  const text = String(rawCell).trim().replace(/[¥￥,\s]/g, '');
  if (!text || !PRICE_PATTERN.test(text)) return null;
  return new Decimal(text).gt(0) ? text : null;
}

function formatQuoteDate(rawCell, defaultYear) {
  if (rawCell === null || rawCell === undefined || String(rawCell).trim() === '') {
    return { quoteDate: null, inferredYear: false };
  }
  if (rawCell instanceof Date && !Number.isNaN(rawCell.getTime())) {
    const y = rawCell.getFullYear();
    const m = String(rawCell.getMonth() + 1).padStart(2, '0');
    const d = String(rawCell.getDate()).padStart(2, '0');
    return { quoteDate: `${y}-${m}-${d}`, inferredYear: false };
  }
  if (typeof rawCell === 'number' && Number.isFinite(rawCell) && rawCell > 20000 && rawCell < 100000) {
    const parsed = XLSX.SSF.parse_date_code(rawCell);
    if (parsed && parsed.y && parsed.m && parsed.d) {
      const m = String(parsed.m).padStart(2, '0');
      const d = String(parsed.d).padStart(2, '0');
      return { quoteDate: `${parsed.y}-${m}-${d}`, inferredYear: false };
    }
  }
  const text = String(rawCell).trim();
  const fullMatch = /^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})$/.exec(text);
  if (fullMatch) {
    return {
      quoteDate: `${fullMatch[1]}-${fullMatch[2].padStart(2, '0')}-${fullMatch[3].padStart(2, '0')}`,
      inferredYear: false,
    };
  }
  const monthDayMatch = /^(\d{1,2})[月/.-](\d{1,2})日?$/.exec(text);
  if (monthDayMatch) {
    return {
      quoteDate: `${defaultYear}-${monthDayMatch[1].padStart(2, '0')}-${monthDayMatch[2].padStart(2, '0')}`,
      inferredYear: true,
    };
  }
  return { quoteDate: null, inferredYear: false };
}

function strandAreaMm2(count, diameterMm) {
  const area = count * Math.PI * (diameterMm / 2) ** 2;
  return Math.round(area * 100) / 100;
}

function parseCoreColorsToken(rawText) {
  const parens = [...rawText.matchAll(/[（(]([^()（）]+)[）)]/g)].map((m) => m[1]);
  for (const content of parens) {
    if (/^(?:红|黑|白|绿|蓝|黄|棕|灰|橙|紫|金|粉|黄绿|黄注绿)(?:[色]?[,，、\s]+(?:红|黑|白|绿|蓝|黄|棕|灰|橙|紫|金|粉|黄绿|黄注绿)[色]?)+/.test(content.trim())) {
      const colorPart = content.trim().split(/\s+/)[0];
      const tokens = colorPart.split(/[,，、]/).map((s) => s.trim()).filter(Boolean);
      const mapped = tokens.map((t) => COLOR_ALIAS[t]).filter(Boolean);
      if (mapped.length === tokens.length && mapped.length > 0) {
        return { coreColors: mapped, coreColorDescription: colorPart };
      }
    }
  }
  return { coreColors: [], coreColorDescription: undefined };
}

function parseCertificationNote(rawText) {
  const match = /[（(]\s*(注意[:：][^()（）]*CCC[^()（）]*|[^()（）]*没有CCC认证[^()（）]*)\s*[）)]/i.exec(rawText);
  return match ? match[1].trim().replace(/^注意:\s*/, '注意：') : undefined;
}

function parseDragChainCycles(rawText) {
  const m1 = /拖链\s*(\d+万次)/.exec(rawText);
  if (m1) return `拖链${m1[1]}`;
  const m2 = /(\d+万次)\s*拖链线?/.exec(rawText);
  if (m2) return `拖链${m2[1]}`;
  return undefined;
}

function parseReferencePartNos(rawText) {
  const refs = [];
  const seen = new Set();
  const pushRef = (val) => {
    const clean = val.trim();
    if (!clean || seen.has(clean)) return;
    seen.add(clean);
    refs.push(clean);
  };
  for (const m of rawText.matchAll(/\bGT(?:[A-Z0-9]+(?:\.[A-Z0-9]+)+|[A-Z0-9]{4,})\b/gi)) {
    pushRef(m[0].toUpperCase());
  }
  for (const m of rawText.matchAll(/料号[:：\s]*([A-Z0-9-]{5,})/gi)) {
    pushRef(m[1].toUpperCase());
  }
  return refs;
}

function normalizeWireSpecForCompare(rawText) {
  return String(rawText ?? '')
    .normalize('NFKC')
    .replace(/[（(]\s*(?:速通\s*)?GT[^)）]*[)）]/gi, '')
    .replace(/\bGT[A-Z0-9]{4,}(?:\.[A-Z0-9]+)*[)）]?/gi, '')
    .trim()
    .replace(/\s+/g, ' ')
    .toUpperCase();
}

function parseCoreCountAndGauge(cleanedSpec) {
  // 1. 显式混合截面规格，例如：3C*0.14平方+2C*0.5平方
  const compositeAreaMatches = [...cleanedSpec.matchAll(/(\d+)\s*([CP])\s*\*\s*(\d+(?:\.\d+)?)\s*(?:平方|mm2|mm²)/gi)];
  if (compositeAreaMatches.length >= 2) {
    let totalCores = 0;
    let maxArea = 0;
    const parts = [];
    for (const m of compositeAreaMatches) {
      const count = Number(m[1]);
      const unit = m[2].toUpperCase();
      const area = Number(m[3]);
      totalCores += unit === 'P' ? count * 2 : count;
      if (area > maxArea) maxArea = area;
      parts.push(`${count}${unit}*${area}mm²`);
    }
    return {
      coreCount: totalCores,
      conductorAreaMm2: maxArea,
      compositeSpec: parts.join(' + '),
    };
  }

  // 2. 分组屏蔽或复合结构（如 (7/0.16TC*PVC*1.0*2P+AL)PVC中被OD4.5+11/0.16TC*PVC*1.1*5C）
  const groupedSegments = [...cleanedSpec.matchAll(/(\d+)\s*\/\s*(\d+(?:\.\d+)?)\s*(TC|BC)[^+]*?\*(\d+)\s*([CP])(?=\+|[\s)）]|$)/gi)];
  if (groupedSegments.length >= 2) {
    let totalCores = 0;
    let maxArea = 0;
    const parts = [];
    for (const m of groupedSegments) {
      const strands = Number(m[1]);
      const d = Number(m[2]);
      const metal = m[3].toUpperCase();
      const count = Number(m[4]);
      const unit = m[5].toUpperCase();
      totalCores += unit === 'P' ? count * 2 : count;
      const area = strandAreaMm2(strands, d);
      if (area > maxArea) maxArea = area;
      parts.push(`${count}${unit}(${strands}/${d}${metal})`);
    }
    return {
      coreCount: totalCores,
      conductorAreaMm2: maxArea,
      compositeSpec: parts.join(' + '),
    };
  }

  // 3. 嵌套对数结构，例如 (28/0.08BC*HDPE*0.94*1P+无纺布)4C -> 4 组 1P = 8 芯
  const nestedPairMatch = /\*1P[^)]*\)\s*(\d+)\s*C\b/i.exec(cleanedSpec);
  let coreCount;
  if (nestedPairMatch) {
    coreCount = Number(nestedPairMatch[1]) * 2;
  } else {
    const pairMatch = /(?:^|[*\sXx×（(])(\d+)\s*P(?=\b|\*|×|x|X|\s|\+|（|\(|[)）]|$)/i.exec(cleanedSpec);
    const coreMatch = /(?:^|[*\sXx×（(])(\d+)\s*C(?=\b|\*|×|x|X|\s|\+|（|\(|[)）]|$)/i.exec(cleanedSpec);
    if (pairMatch) {
      coreCount = Number(pairMatch[1]) * 2;
    } else if (coreMatch) {
      coreCount = Number(coreMatch[1]);
    }
  }

  // 4. 线规：优先显式 AWG，其次显式平方/mm²，否则按导体绞合股数计算截面积
  const awgMatch = /\b(\d+)\s*AWG\b/i.exec(cleanedSpec);
  const areaMatch = /(\d+(?:\.\d+)?)\s*(?:平方|mm2|mm²)/i.exec(cleanedSpec);
  const strandMatch = /(\d+)\s*\/\s*(\d+(?:\.\d+)?)\s*(TC|BC)\b/i.exec(cleanedSpec);

  if (awgMatch) {
    return {
      coreCount,
      awg: Number(awgMatch[1]),
      conductorAreaMm2: undefined,
      compositeSpec: undefined,
    };
  }
  if (areaMatch) {
    return {
      coreCount,
      awg: undefined,
      conductorAreaMm2: Number(areaMatch[1]),
      compositeSpec: undefined,
    };
  }
  if (strandMatch) {
    return {
      coreCount,
      awg: undefined,
      conductorAreaMm2: strandAreaMm2(Number(strandMatch[1]), Number(strandMatch[2])),
      compositeSpec: undefined,
    };
  }
  return { coreCount, awg: undefined, conductorAreaMm2: undefined, compositeSpec: undefined };
}

function extractJacketColor(text) {
  if (/(?:^|\s)黑色(?:\s|$|改性PVC|PVC|PUR|TPU)/i.test(text)) {
    return 'black';
  }
  if (/(?:^|\s)绿色(?:\s|$|改性PVC|PVC|PUR|TPU)/i.test(text)) {
    return 'green';
  }
  return undefined;
}

export function parseWireSpecText(rawSpec, hints = {}) {
  const description = String(rawSpec ?? '').normalize('NFKC').trim().replace(/\s+/g, ' ');
  if (!description) {
    throw new Error('产品规格为空');
  }

  const summaryText = hints?.summaryText
    ? String(hints.summaryText).normalize('NFKC').trim().replace(/\s+/g, ' ')
    : '';
  const combinedText = summaryText ? `${description} ${summaryText}` : description;

  const certificationNote = parseCertificationNote(description);
  const dragChainCycles = parseDragChainCycles(combinedText);
  const referencePartNos = parseReferencePartNos(combinedText);
  const { coreColors, coreColorDescription } = parseCoreColorsToken(description);

  // 去除括号内注释/料号以免干扰结构解析
  const cleanedSpec = description
    .replace(/[（(]\s*(?:注意[:：][^()（）]*|[^()（）]*没有CCC认证[^()（）]*)\s*[）)]/gi, ' ')
    .replace(/\s+/g, ' ')
    .trim();

  const ulMatch = /\bUL\s*(\d{3,6})\b/i.exec(cleanedSpec)
    ?? (summaryText ? /\bUL\s*(\d{3,6})\b/i.exec(summaryText) : null);
  const ulNumber = ulMatch ? `UL${ulMatch[1]}` : undefined;

  const catMatch = /\bCAT\.?\s*(5E|6A|6|7)\b/i.exec(cleanedSpec);
  const cableStandard = catMatch ? `CAT.${catMatch[1].toUpperCase()}` : undefined;

  // 外被材质：识别 TPU / PUR / 改性PVC->PVC / PVC（按文本最后出现的护套材质，避免被内芯绝缘 PVC 干扰）
  const jacketMatches = [...cleanedSpec.matchAll(/\b(TPU|PUR|改性PVC|PVC)\b/gi)];
  let jacketMaterial;
  for (let i = jacketMatches.length - 1; i >= 0; i -= 1) {
    const token = jacketMatches[i][1].toUpperCase();
    // 跳过“PVC*1.2*”这种绝缘层紧邻星号的片段（除非全句只有一个）
    const endIdx = (jacketMatches[i].index ?? 0) + jacketMatches[i][0].length;
    if (cleanedSpec[endIdx] === '*' && jacketMatches.length > 1) continue;
    jacketMaterial = token === '改性PVC' ? 'PVC' : token;
    break;
  }
  if (!jacketMaterial && jacketMatches.length > 0) {
    const last = jacketMatches[jacketMatches.length - 1][1].toUpperCase();
    jacketMaterial = last === '改性PVC' ? 'PVC' : last;
  }

  // 外径 OD：取最后一个 OD，避免误取 “(…)PVC中被OD4.5”
  const odMatches = [...cleanedSpec.matchAll(/\bOD\s*[:：]?\s*(\d+(?:\.\d+)?)\b/gi)];
  const outerDiameterMm = odMatches.length > 0 ? Number(odMatches[odMatches.length - 1][1]) : undefined;

  // 外被颜色：未明确写明则留空（undefined）；可从线材价格表摘要列补充明确外被色
  const jacketColor = extractJacketColor(cleanedSpec) ?? (summaryText ? extractJacketColor(summaryText) : undefined);

  // 屏蔽与编织
  const hasShield = /\+AL\b|编织|\+B\b|\+F\+W\+B\b/i.test(cleanedSpec);
  const coverageMatch = /(\d{1,3})%\s*编织/.exec(cleanedSpec);
  const shieldCoverageDescription = coverageMatch ? `${coverageMatch[1]}%` : undefined;
  const shieldCoverageRatio = coverageMatch ? Number(coverageMatch[1]) / 100 : undefined;

  const braidMatchB = /(B\d+\/\d+\/[\d.]+(?:TC|BC))/i.exec(cleanedSpec);
  const braidMatchParen = /\+B\s*\(\s*([^()]+?)\s*\)/i.exec(cleanedSpec);
  let braidStructureDescription;
  let braidStructure;
  if (braidMatchB) {
    braidStructureDescription = braidMatchB[1].toUpperCase();
    const parts = braidStructureDescription.slice(1).split('/');
    if (parts.length === 3) {
      braidStructure = `${parts[0]}*${parts[1]}/${parts[2]}`;
    }
  } else if (braidMatchParen) {
    braidStructureDescription = braidMatchParen[1].trim();
  }

  // 导体结构与材料
  const strandMatch = /(\d+\/[\d.]+(?:TC|BC))/i.exec(cleanedSpec);
  const conductorStructure = strandMatch ? strandMatch[1].toUpperCase() : undefined;
  let conductorMaterial;
  if (conductorStructure?.endsWith('TC')) conductorMaterial = '镀锡铜丝';
  else if (conductorStructure?.endsWith('BC')) conductorMaterial = '裸铜丝';

  // 绝缘材质与绝缘外径
  const insMatch = /\*(HDPE|改性PP|PP|PVC)\*(?:ID[:：]?)?(\d+(?:\.\d+)?)/i.exec(cleanedSpec);
  const insParenMatch = /\((HDPE|改性PP|PP|PVC)\s+ID[:：]?\s*(\d+(?:\.\d+)?)/i.exec(cleanedSpec);
  const insulationMaterial = (insMatch?.[1] ?? insParenMatch?.[1]) || undefined;
  const insulationDiameterMm = insMatch?.[2]
    ? Number(insMatch[2])
    : insParenMatch?.[2]
      ? Number(insParenMatch[2])
      : undefined;

  const { coreCount, awg, conductorAreaMm2, compositeSpec } = parseCoreCountAndGauge(cleanedSpec);

  if (!jacketMaterial) throw new Error(`无法识别外被材质：${description}`);
  if (!coreCount || !Number.isInteger(coreCount) || coreCount < 1 || coreCount > 100) {
    throw new Error(`无法识别芯数：${description}`);
  }
  if (outerDiameterMm === undefined || !Number.isFinite(outerDiameterMm) || outerDiameterMm <= 0) {
    throw new Error(`无法识别外径 OD：${description}`);
  }
  if (awg === undefined && (conductorAreaMm2 === undefined || !Number.isFinite(conductorAreaMm2) || conductorAreaMm2 <= 0)) {
    throw new Error(`无法识别线规/截面积：${description}`);
  }
  if (coreColors.length !== 0 && coreColors.length !== coreCount) {
    throw new Error(`芯线颜色数量 (${coreColors.length}) 与芯数 (${coreCount}) 不一致：${description}`);
  }

  const modelPrefix = cableStandard || ulNumber || jacketMaterial;
  const gaugeTag = awg !== undefined ? `${awg}AWG` : `${conductorAreaMm2}MM2`;
  const shortHash = crypto.createHash('sha256').update(description).digest('hex').slice(0, 6);
  const model = referencePartNos.length === 1
    ? referencePartNos[0]
    : `${modelPrefix}-${coreCount}C-${gaugeTag}-${hasShield ? 'SH' : 'NS'}-OD${outerDiameterMm}-${shortHash}`.toUpperCase();
  const code = `wq-${crypto.createHash('sha256').update(description).digest('hex').slice(0, 16)}`;

  const spec = {
    kind: 'jacketed',
    jacketMaterial,
    ...(jacketColor ? { jacketColor } : {}),
    coreCount,
    shielded: hasShield,
    coreColors,
    ...(ulNumber ? { ulNumber } : {}),
    ...(awg !== undefined ? { awg } : { conductorAreaMm2 }),
    outerDiameterMm,
    ...(conductorMaterial ? { conductorMaterial } : {}),
    ...(conductorStructure ? { conductorStructure } : {}),
    ...(insulationMaterial ? { insulationMaterial } : {}),
    ...(insulationDiameterMm !== undefined ? { insulationDiameterMm } : {}),
    ...(braidStructure ? { braidStructure } : {}),
    ...(braidStructureDescription ? { braidStructureDescription } : {}),
    ...(shieldCoverageRatio !== undefined ? { shieldCoverageRatio } : {}),
    ...(shieldCoverageDescription ? { shieldCoverageDescription } : {}),
    ...(coreColorDescription ? { coreColorDescription } : {}),
    ...(cableStandard ? { cableStandard } : {}),
    ...(dragChainCycles ? { dragChainCycles } : {}),
    ...(certificationNote ? { certificationNote } : {}),
    ...(referencePartNos.length > 0 ? { referencePartNos } : {}),
    ...(compositeSpec ? { compositeSpec } : {}),
  };

  const name = description.slice(0, 200);
  const priceSpecification = JSON.stringify([
    'jacketed',
    awg ?? null,
    coreCount,
    hasShield,
    jacketMaterial,
    jacketColor ?? '',
    outerDiameterMm,
    ulNumber || '',
    coreColors,
    ...(conductorAreaMm2 === undefined ? [] : [conductorAreaMm2]),
  ]);

  return {
    code,
    name,
    model,
    description,
    spec,
    priceSpecification,
  };
}

function formatMoqNote(rawNote) {
  const clean = String(rawNote ?? '').trim();
  if (!clean) return null;
  if (/^\d+\s*[mM]$/.test(clean)) {
    return `MOQ${clean.replace(/\s*[mM]$/, '米')}`;
  }
  return clean;
}

function findHeaderRow(rows) {
  for (let r = 0; r < rows.length; r += 1) {
    const cells = rows[r].map((c) => String(c ?? '').trim());
    const specIdx = cells.findIndex((c) => c === '产品规格' || c.includes('产品规格'));
    const priceIdx = cells.findIndex((c) => c === '报价/米' || c.includes('报价'));
    if (specIdx !== -1 && priceIdx !== -1) {
      return {
        format: 'quote-sheet',
        headerRowIndex: r,
        dateIdx: cells.findIndex((c) => c === '日期' || c.includes('日期')),
        companyIdx: cells.findIndex((c) => c === '公司名称' || c.includes('公司')),
        specIdx,
        detailSpecIdx: -1,
        priceIdx,
        copperIdx: cells.findIndex((c) => c === '铜价区间' || c.includes('铜价')),
        noteIdx: cells.findIndex((c) => c === '备注' || c.includes('备注')),
      };
    }

    const summaryIdx = cells.findIndex((c) => c === '线材规格' || c.includes('线材规格'));
    const sheetPriceIdx = cells.findIndex((c) => c === '葛藤价格' || c === '报价/米');
    if (summaryIdx !== -1 && sheetPriceIdx !== -1) {
      const detailSpecIdx = sheetPriceIdx + 1 < cells.length && !cells[sheetPriceIdx + 1]
        ? sheetPriceIdx + 1
        : -1;
      return {
        format: 'price-sheet',
        headerRowIndex: r,
        dateIdx: cells.findIndex((c) => c === '日期' || c.includes('日期')),
        companyIdx: -1,
        specIdx: summaryIdx,
        detailSpecIdx,
        priceIdx: sheetPriceIdx,
        copperIdx: cells.findIndex((c) => c === '铜价区间' || c.includes('铜价')),
        noteIdx: cells.findIndex((c) => c === 'MOQ' || c === '备注' || c.includes('备注')),
      };
    }
  }
  return null;
}

export function dedupeParsedWireEntries(parsedEntries) {
  const dedupedByCode = new Map();
  const duplicates = [];
  for (const entry of parsedEntries) {
    const existing = dedupedByCode.get(entry.catalogItem.code);
    if (!existing) {
      dedupedByCode.set(entry.catalogItem.code, entry);
      continue;
    }
    const existingDate = existing.priceRow.quote_date || '';
    const nextDate = entry.priceRow.quote_date || '';
    if (nextDate >= existingDate) {
      duplicates.push({
        code: entry.catalogItem.code,
        keptRow: `${entry.sheetName}:${entry.rowNumber}`,
        replacedRow: `${existing.sheetName}:${existing.rowNumber}`,
      });
      dedupedByCode.set(entry.catalogItem.code, entry);
    } else {
      duplicates.push({
        code: entry.catalogItem.code,
        keptRow: `${existing.sheetName}:${existing.rowNumber}`,
        replacedRow: `${entry.sheetName}:${entry.rowNumber}`,
      });
    }
  }
  return {
    items: [...dedupedByCode.values()],
    duplicates,
  };
}

export function partitionExistingBaselineWires(entries, existingDbWires = []) {
  const existingCodes = new Set();
  const existingModels = new Set();
  const existingNormalizedSpecs = new Set();
  const byCode = new Map();
  const byModel = new Map();
  const bySpec = new Map();

  for (const dbWire of existingDbWires) {
    const codeKey = String(dbWire.code ?? '').trim().toUpperCase();
    const modelKey = String(dbWire.model ?? '').trim().toUpperCase();
    const specKey = normalizeWireSpecForCompare(dbWire.description);
    if (codeKey) {
      existingCodes.add(codeKey);
      byCode.set(codeKey, dbWire);
    }
    if (modelKey) {
      existingModels.add(modelKey);
      byModel.set(modelKey, dbWire);
    }
    if (specKey) {
      existingNormalizedSpecs.add(specKey);
      bySpec.set(specKey, dbWire);
    }
  }

  const toImport = [];
  const skippedExisting = [];

  for (const entry of entries) {
    const codeKey = String(entry.catalogItem.code ?? '').trim().toUpperCase();
    const modelKey = String(entry.catalogItem.model ?? '').trim().toUpperCase();
    const hintKey = String(entry.modelHint ?? '').trim().toUpperCase();
    const specKey = normalizeWireSpecForCompare(entry.catalogItem.description);

    let matchedDb = null;
    let reason = '';
    if (codeKey && existingCodes.has(codeKey)) {
      matchedDb = byCode.get(codeKey);
      reason = 'code';
    } else if (hintKey && (existingModels.has(hintKey) || existingCodes.has(hintKey))) {
      matchedDb = byModel.get(hintKey) ?? byCode.get(hintKey);
      reason = 'modelHint';
    } else if (modelKey && (existingModels.has(modelKey) || existingCodes.has(modelKey))) {
      matchedDb = byModel.get(modelKey) ?? byCode.get(modelKey);
      reason = 'model';
    } else if (specKey && existingNormalizedSpecs.has(specKey)) {
      matchedDb = bySpec.get(specKey);
      reason = 'description';
    }

    if (matchedDb) {
      skippedExisting.push({
        entry,
        reason,
        existingCode: matchedDb.code,
        existingModel: matchedDb.model,
      });
    } else {
      toImport.push(entry);
    }
  }

  return { toImport, skippedExisting };
}

export function parseWireQuoteWorkbook(sourceInput, options = {}) {
  const defaultYear = options.defaultYear ?? new Date().getFullYear();
  const sourceName = options.sourceName
    ?? (typeof sourceInput === 'string' ? path.basename(sourceInput) : 'wire-quotes.xlsx');
  const book = typeof sourceInput === 'string'
    ? XLSX.readFile(sourceInput, { raw: true })
    : XLSX.read(sourceInput, { type: 'buffer', raw: true });

  const sheetNames = options.sheetName ? [options.sheetName] : book.SheetNames;
  const parsedEntries = [];
  const errors = [];
  const warnings = [];

  for (const sheetName of sheetNames) {
    const sheet = book.Sheets[sheetName];
    if (!sheet) continue;
    const rows = XLSX.utils.sheet_to_json(sheet, { header: 1, defval: '', raw: true });
    const header = findHeaderRow(rows);
    if (!header) continue;

    for (let i = header.headerRowIndex + 1; i < rows.length; i += 1) {
      const cells = rows[i];
      if (!cells || cells.every((c) => String(c ?? '').trim() === '')) continue;
      const rowNumber = i + 1;

      const summarySpec = String(cells[header.specIdx] ?? '').trim();
      const detailSpec = header.detailSpecIdx >= 0
        ? String(cells[header.detailSpecIdx] ?? '').trim()
        : '';
      const rawSpec = detailSpec || summarySpec;
      if (!rawSpec) continue;

      const taxIncludedPrice = normalizePrice(cells[header.priceIdx]);
      if (!taxIncludedPrice) {
        errors.push({ sheetName, rowNumber, rawSpec, reason: `无效含税报价/米: "${cells[header.priceIdx]}"` });
        continue;
      }

      const { quoteDate, inferredYear } = header.dateIdx >= 0
        ? formatQuoteDate(cells[header.dateIdx], defaultYear)
        : { quoteDate: null, inferredYear: false };
      if (inferredYear) {
        warnings.push(`${sheetName} 第 ${rowNumber} 行日期 "${cells[header.dateIdx]}" 缺少跨年信息，已按 ${defaultYear} 年补全为 ${quoteDate}`);
      }

      const copperPriceRange = header.copperIdx >= 0
        ? String(cells[header.copperIdx] ?? '').trim() || null
        : null;
      const moqNote = header.noteIdx >= 0
        ? formatMoqNote(cells[header.noteIdx])
        : null;

      let modelHint = null;
      if (header.format === 'price-sheet') {
        for (let c = header.priceIdx + 1; c < cells.length; c += 1) {
          if (c === header.detailSpecIdx || c === header.copperIdx || c === header.noteIdx) continue;
          const val = String(cells[c] ?? '').trim();
          if (/^[A-Z]{2,}-[A-Z0-9-]+$/i.test(val)) {
            modelHint = val.toUpperCase();
            break;
          }
        }
      }

      try {
        const parsed = parseWireSpecText(rawSpec, detailSpec ? { summaryText: summarySpec } : {});
        const id = deterministicUuid(`wire-quote:${parsed.code}`);
        parsedEntries.push({
          sheetName,
          rowNumber,
          ...(modelHint ? { modelHint } : {}),
          catalogItem: {
            id,
            kind: 'wire',
            code: parsed.code,
            name: parsed.name,
            model: parsed.model,
            supplier_id: null,
            resource_group: '护套线',
            description: parsed.description,
            image_path: 'catalog/wire/shared/jacketed-wire.png',
            image_variants: {},
            sort_order: 600 + parsedEntries.length,
            spec: parsed.spec,
          },
          priceRow: {
            kind: 'wire',
            resource_id: id,
            name: parsed.name,
            specification: parsed.priceSpecification,
            length_mm: 0,
            unit: '元/米',
            tax_included_price: taxIncludedPrice,
            source_name: sourceName,
            copper_price_range: copperPriceRange,
            quote_date: quoteDate,
            moq_note: moqNote,
          },
        });
      } catch (cause) {
        errors.push({
          sheetName,
          rowNumber,
          rawSpec,
          reason: cause instanceof Error ? cause.message : String(cause),
        });
      }
    }
  }

  if (parsedEntries.length === 0 && errors.length === 0) {
    throw new Error('未在工作簿中找到包含“产品规格/报价/米”或“线材规格/葛藤价格”的数据表头。');
  }

  // 按规格去重：同一规格出现多次报价时，保留较新的报价日期（日期相同或均为空时保留最后一条）
  const { items, duplicates } = dedupeParsedWireEntries(parsedEntries);

  return {
    sourceName,
    totalParsed: parsedEntries.length,
    items,
    duplicates,
    warnings,
    errors,
  };
}
