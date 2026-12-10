# 交叉核对 GBK 解码表（三方核对）。
#
# 数据链：WHATWG Encoding 规范索引（indexes.json 的 gb18030 数组）
#        → gen_gbk_table.mjs 生成 dump + Dart 表
#        → 本脚本独立验证两条链路。
#
# 核对一（规范 → dump）：Python 按 WHATWG 规范算法独立把 pointer 换算成
#        (lead, trail) 字节对，与 dump 的槽位键逐项比对——验证生成脚本的槽位数学。
# 核对二（Python 编解码器 → dump）：Python 内置 gbk 编解码器逐双字节序列解码，
#        与 dump 中「Python 也有映射」的槽逐槽比对；Python 缺的槽是已知实现差异
#        （WHATWG 索引是稠密的 23940 槽，含用户区/兼容区补洞映射；Python 严格
#        gbk/CP936 只定义其中 21791 槽），数量记录进报告；Python 有而 dump 没有
#        的槽不允许出现。
# 单字节：WHATWG 行为是 0x00–0x7F 恒等映射、0x80→U+20AC、0x81–0xFF 为 lead
#        字节、0xFF 与非法序列→U+FFFD；Python 单字节探测用于记录口径（0x80
#        在 Python 严格模式报错，属已知差异，Dart 解码器按 WHATWG 实现）。
#
# 运行：python verify_gbk_table.py
import json
import sys
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8")

HERE = Path(__file__).resolve().parent
DUMP = HERE / "gbk_table_dump.json"
SPEC = HERE / "indexes.json"

LEAD_MIN, LEAD_MAX = 0x81, 0xFE
TRAIL_MIN, TRAIL_MAX = 0x40, 0xFE
EXCLUDED_TRAIL = 0x7F
SLOTS_PER_LEAD = TRAIL_MAX - TRAIL_MIN + 1 - 1  # 190，排除 0x7F


def slot_key(lead: int, trail: int) -> str:
    return f"{lead:02x}{trail:02x}"


def pointer_to_pair(pointer: int) -> tuple[int, int]:
    """WHATWG 规范算法：lead = pointer/190 + 0x81；trail 按 r 是否 < 0x3F 决定 +0x40 或 +0x41。"""
    lead = pointer // SLOTS_PER_LEAD + LEAD_MIN
    r = pointer % SLOTS_PER_LEAD
    trail = r + TRAIL_MIN if r < 0x3F else r + TRAIL_MIN + 1
    return lead, trail


def py_decode_pair(lead: int, trail: int) -> str | None:
    try:
        return f"{ord(bytes([lead, trail]).decode('gbk')):04x}"
    except UnicodeDecodeError:
        return None


def main() -> int:
    dump = json.loads(DUMP.read_text(encoding="utf-8"))
    meta = dump["meta"]
    dump_table: dict[str, str] = dump["table"]

    spec = json.loads(SPEC.read_text(encoding="utf-8"))
    index = spec["gb18030"]
    if len(index) != meta["totalSlots"]:
        print(f"[meta] 规范索引 {len(index)} 项 != dump totalSlots {meta['totalSlots']}")
        return 1

    # ---- 核对一：规范索引 → 槽位数学 ----
    spec_table: dict[str, str] = {}
    for pointer, cp in enumerate(index):
        lead, trail = pointer_to_pair(pointer)
        spec_table[slot_key(lead, trail)] = f"{cp:04x}"
    keys_diff = set(spec_table) ^ set(dump_table)
    val_diff = [k for k in spec_table if k in dump_table and spec_table[k] != dump_table[k]]
    print(f"[spec] 规范索引 {len(spec_table)} 槽；槽位键差异 {len(keys_diff)}，值差异 {len(val_diff)}")
    if keys_diff or val_diff:
        for k in list(keys_diff)[:5]:
            print(f"  键差异：{k} spec={spec_table.get(k)} dump={dump_table.get(k)}")
        for k in val_diff[:5]:
            print(f"  值差异：槽 {k} spec={spec_table[k]} dump={dump_table[k]}")
        return 1

    # ---- 核对二：Python gbk 编解码器（共有槽必须全等）----
    py_table: dict[str, str] = {}
    for lead in range(LEAD_MIN, LEAD_MAX + 1):
        for trail in range(TRAIL_MIN, TRAIL_MAX + 1):
            if trail == EXCLUDED_TRAIL:
                continue
            cp = py_decode_pair(lead, trail)
            if cp is not None:
                py_table[slot_key(lead, trail)] = cp
    both = {k for k in py_table if k in dump_table}
    mismatches = [k for k in both if py_table[k] != dump_table[k]]
    only_py = sorted(set(py_table) - set(dump_table))
    print(
        f"[python] Python gbk 重建 {len(py_table)} 槽；与 dump 共有 {len(both)} 槽，"
        f"值差异 {len(mismatches)} 处；Python 缺 {len(dump_table) - len(both)} 槽"
        f"（WHATWG 用户区补洞，已知实现差异）；仅 Python 有 {len(only_py)} 槽"
    )
    if mismatches:
        for k in mismatches[:10]:
            print(f"  槽 {k}: dump={dump_table[k]} python={py_table[k]}")
        return 1
    if only_py:
        for k in only_py[:10]:
            print(f"  仅 Python 有：槽 {k} -> {py_table[k]}")
        return 1

    # ---- 单字节口径记录 ----
    p80 = py_decode_pair(0x80, 0x41)  # 0x80 不是合法 lead，Python 报错属预期
    print(
        f"[single] 口径：0x00-0x7F 恒等、0x80→U+20AC（WHATWG；Python 严格模式报错）、"
        f"0x81-0xFE 为 lead、0xFF/非法序列→U+FFFD（Dart 解码器按此实现，Dart 单测覆盖）"
    )

    print(
        f"CROSS-CHECK OK: dump 与 WHATWG 规范索引逐槽全等（{len(spec_table)} 槽）；"
        f"Python gbk 共有槽全等（{len(both)} 槽）；Python 缺槽 {len(dump_table) - len(both)} 个为已知实现差异"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
