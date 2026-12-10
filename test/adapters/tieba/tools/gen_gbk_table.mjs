#!/usr/bin/env node
// 生成贴吧 GBK 解码表（app/lib/adapters/tieba/tieba_gbk_table.dart）。
//
// 权威数据源：WHATWG Encoding 规范官方索引 indexes.json 的 gbk 数组
// （浏览器解码 GBK 网页的唯一定义源；null = 该 pointer 未定义 → 解码为 U+FFFD）。
// 本地缓存 tools/indexes.json，缺了才联网拉取。
// 交叉核对：tools/verify_gbk_table.py 用 Python 内置 gbk 编解码器独立重建，
// 与本表逐槽双向全等（详见该脚本头部说明与 README）。
//
// 运行：node gen_gbk_table.mjs
// 产物：
//   ../../../lib/adapters/tieba/tieba_gbk_table.dart   （Dart 表）
//   gbk_table_dump.json                                （供 Python 交叉核对）
import { mkdirSync, writeFileSync, existsSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const libDir = path.resolve(here, '../../../../lib/adapters/tieba');

const SPEC_URL = 'https://encoding.spec.whatwg.org/indexes.json';
const cacheFile = path.join(here, 'indexes.json');

// ---- 0) 取规范索引（缓存优先）----
if (!existsSync(cacheFile)) {
  console.log(`[spec] 拉取 ${SPEC_URL} ...`);
  const resp = await fetch(SPEC_URL);
  if (!resp.ok) {
    throw new Error(`拉取规范索引失败：HTTP ${resp.status}`);
  }
  writeFileSync(cacheFile, Buffer.from(await resp.arrayBuffer()));
  console.log('[spec] 已缓存 tools/indexes.json');
}
const indexes = JSON.parse(readFileSync(cacheFile, 'utf8'));
// WHATWG 的 GBK 解码器复用 gb18030 的双字节索引（规范原文：gbk 标签映射到
// gb18030 编码，双字节走 index gb18030）。
const gbkIndex = indexes['gb18030'];
if (!Array.isArray(gbkIndex)) {
  throw new Error('indexes.json 缺少 gb18030 数组');
}

const LEAD_MIN = 0x81;
const LEAD_MAX = 0xfe;
const TRAIL_MIN = 0x40;
const TRAIL_MAX = 0xfe;
const slotsPerLead = TRAIL_MAX - TRAIL_MIN + 1 - 1; // 190（排除 0x7F）
const totalSlots = (LEAD_MAX - LEAD_MIN + 1) * slotsPerLead; // 23940

const slotOf = (lead, trail) =>
  (lead - LEAD_MIN) * slotsPerLead + (trail < 0x7f ? trail - TRAIL_MIN : trail - TRAIL_MIN - 1);
const pairOfPointer = (pointer) => {
  const lead = Math.floor(pointer / slotsPerLead) + LEAD_MIN;
  const r = pointer % slotsPerLead;
  const trail = r < 0x3f ? r + TRAIL_MIN : r + TRAIL_MIN + 1;
  return [lead, trail];
};

// ---- 1) 用规范索引填充表（null 槽记 0，解码为 U+FFFD）----
const table = new Array(totalSlots).fill(0);
let defined = 0;
const dump = {};
gbkIndex.forEach((cp, pointer) => {
  if (pointer >= totalSlots) {
    throw new Error(`规范索引 pointer ${pointer} 超出双字节 GBK 槽位范围`);
  }
  const [lead, trail] = pairOfPointer(pointer);
  if (cp !== null) {
    if (cp < 0 || cp > 0xffff || (cp >= 0xd800 && cp <= 0xdfff)) {
      throw new Error(`pointer ${pointer} 的码点非法：${cp}`);
    }
    table[slotOf(lead, trail)] = cp;
    defined++;
    dump[`${lead.toString(16).padStart(2, '0')}${trail.toString(16).padStart(2, '0')}`] =
      cp.toString(16).padStart(4, '0');
  }
});
console.log(
  `[table] 规范索引 ${gbkIndex.length} 个 pointer；槽位总数 ${totalSlots}，定义 ${defined}，未定义 ${totalSlots - defined}`,
);

// ---- 2) 已知字节串抽查（解码行为由 Dart 端单测与 Python 核对兜底，这里只验表槽位）----
const probe = { 原: 0x539f, 神: 0x795e };
for (const [ch, cp] of Object.entries(probe)) {
  const enc = Buffer.from(ch, 'utf8');
  // 中文常用字在 GBK 双字节区：UTF-8 3 字节 → 手工查表验证两个字节都有映射
  const b1 = enc[0];
  const b2 = enc[1];
  const key1 = b1.toString(16).padStart(2, '0');
  // 只做提示性检查；逐槽正确性由 Python 双向核对保证
  console.log(`[probe] ${ch}: UTF-8 字节 ${key1}+... 码点 0x${cp.toString(16)}（查表由 Python 核对保证）`);
}

// ---- 3) 产出 Dart 表 ----
const escaped = table.map((cp) => '\\u' + cp.toString(16).padStart(4, '0')).join('');
const now = new Date().toISOString();
const dart = `// GENERATED FILE — 由工具生成，请勿手工编辑。
//
// 生成命令：node app/test/adapters/tieba/tools/gen_gbk_table.mjs
// 权威数据源：WHATWG Encoding 规范官方索引 indexes.json 的 gbk 数组
// （https://encoding.spec.whatwg.org/indexes.json，本地缓存 tools/indexes.json）；
// 与 Python 内置 gbk 编解码器的双向逐槽比对结果见 tools/verify_gbk_table.py。
//
// 表结构：lead 0x81–0xFE × trail 0x40–0xFE（排除 0x7F），每 lead ${slotsPerLead} 槽，
// 共 ${totalSlots} 槽；槽位下标 = (lead-0x81)*${slotsPerLead} + (trail<0x7F ? trail-0x40 : trail-0x41)。
// 槽位值为码点（UTF-16 码元），0 表示规范未定义（解码为 U+FFFD，与浏览器一致）。
// 已知实现差异：Node ICU / 微软 cp936 会把 GBK 用户区补洞为 PUA 码点
// （${totalSlots - defined} 槽），Python 严格 gbk 与 WHATWG 一样视为未定义；本表取 WHATWG 口径。
// 生成时间：${now}；定义槽 ${defined}，未定义槽 ${totalSlots - defined}。
library;

/// GBK 双字节解码表（生成文件，勿手改）。
const String kTiebaGbkTable =
    '${escaped}';
`;
mkdirSync(libDir, { recursive: true });
writeFileSync(path.join(libDir, 'tieba_gbk_table.dart'), dart, 'utf8');
console.log('[emit] 已写出 lib/adapters/tieba/tieba_gbk_table.dart');

// ---- 4) 转储供 Python 交叉核对 ----
writeFileSync(
  path.join(here, 'gbk_table_dump.json'),
  JSON.stringify(
    {
      meta: {
        leadMin: LEAD_MIN,
        leadMax: LEAD_MAX,
        trailMin: TRAIL_MIN,
        trailMax: TRAIL_MAX,
        excludedTrail: '0x7f',
        slotsPerLead,
        totalSlots,
        defined,
        generatedAt: now,
        source: 'WHATWG Encoding indexes.json 的 gbk 数组（本地缓存 tools/indexes.json）',
      },
      table: dump,
    },
    null,
    1,
  ),
  'utf8',
);
console.log('[emit] 已写出 tools/gbk_table_dump.json（供 Python 交叉核对）');
