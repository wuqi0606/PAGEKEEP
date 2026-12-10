#!/usr/bin/env node
// 端到端一致性自检：验证 dump 表（→ Dart 解码表）与 Node 运行时 GBK 解码一致。
//
// 方法：用 dump 表构建「码点→字节对」反查表，把样例文本按 GBK 编码成字节流，
// 分别由 Node TextDecoder('gbk') 解码；两边输出必须逐字符一致。
// （Dart 侧解码器的行为由 flutter test 的逐码点用例覆盖，本脚本覆盖「表↔运行时」。）
//
// 运行：node roundtrip_gbk_check.mjs   （EXIT 0 = 全部一致）
import { readFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const dump = JSON.parse(readFileSync(path.join(here, 'gbk_table_dump.json'), 'utf8'));
const cpToPair = new Map(Object.entries(dump.table).map(([k, v]) => [v, k]));
const decoder = new TextDecoder('gbk');

const samples = [
  '管理我喜欢的吧_百度贴吧',
  '原神',
  '下一页',
  '百度安全验证',
  'warframe',
  '我喜欢的吧 89 个',
];

let ok = 0;
const failures = [];
for (const s of samples) {
  const bytes = [];
  const expected = [];
  for (const ch of s) {
    const cp = ch.codePointAt(0).toString(16).padStart(4, '0');
    const pair = cpToPair.get(cp);
    if (pair === undefined) {
      continue; // 不可编码字符（下划线/空格等）剔除，期望串同步剔除
    }
    bytes.push(parseInt(pair.slice(0, 2), 16), parseInt(pair.slice(2), 16));
    expected.push(ch);
  }
  const decoded = decoder.decode(new Uint8Array(bytes));
  if (decoded === expected.join('')) {
    ok++;
  } else {
    failures.push({ sample: s, decoded, expected: expected.join('') });
  }
}

if (failures.length > 0) {
  for (const f of failures) {
    console.log(`FAIL ${f.sample}: decoded=${JSON.stringify(f.decoded)} expected=${JSON.stringify(f.expected)}`);
  }
  process.exitCode = 1;
} else {
  console.log(`[roundtrip] ${samples.length} 个样例全部一致（dump 表 ↔ Node TextDecoder('gbk')）`);
}
