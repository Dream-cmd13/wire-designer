// 档位长度固定，价格由 pricing_settings 提供，每条成品各计一次。
export const FINISHING_LABOR_NAMES = ['电测', '外观', '包装人工'] as const;
export const FINISHING_LENGTHS_MM = [1000, 5000, 10000, 15000, 20000] as const;
export const MAX_AUTO_QUOTE_LENGTH_MM = 20000;
export const STANDARD_LABOR_NAMES = ['裁线', '去皮', '去外皮', '处理编织', '热缩编织', '焊接', '成型', '沾锡'] as const;
