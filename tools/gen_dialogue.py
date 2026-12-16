#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
从 Java 版 DialoguesBean.java 抽取全部对话文本，生成 Swift 的 Data/DialogueTable.swift。

Java 里对话是用大量字符串拼接写的（"a" + "b" + "c"），手工抄很容易错行错字，
所以这里按 case 解析、把拼接拼回去，保证与源码逐字一致。

用法：python3 tools/gen_dialogue.py
"""

import os
import re
import json

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "素材源/src/com/mymt/bean/DialoguesBean.java")
OUT = os.path.join(ROOT, "MagicTower112/Data/DialogueTable.swift")

# 注释掉的行整行丢掉（作者把废弃分支都注释了，不能当成有效数据）
def strip_comments(text):
    lines = []
    for line in text.split("\n"):
        if line.strip().startswith("//"):
            continue
        lines.append(line)
    return "\n".join(lines)


def join_strings(block):
    """把 new String[]{ ... } 里的若干 "..." 按 Java 的 + 规则拼成完整句子。"""
    # 先按数组元素切：元素之间由 , 分隔，但字符串内部可能有中文逗号，不影响 ASCII 逗号
    parts = []
    buf = ""
    i = 0
    n = len(block)
    while i < n:
        ch = block[i]
        if ch == '"':
            j = i + 1
            s = ""
            while j < n:
                if block[j] == '\\':
                    nxt = block[j + 1]
                    s += {"n": "\n", "t": "\t", '"': '"', '\\': '\\'}.get(nxt, nxt)
                    j += 2
                    continue
                if block[j] == '"':
                    break
                s += block[j]
                j += 1
            buf += s
            i = j + 1
            continue
        if ch == ',':
            parts.append(buf)
            buf = ""
            i += 1
            continue
        # 换行、+ 号、空白一律当拼接处理
        i += 1
    if buf.strip() or parts:
        parts.append(buf)
    return [p for p in parts]


def main():
    text = open(SRC, encoding="utf-8").read()
    text = strip_comments(text)

    # 每个 case N: 到下一个 case 或 } 之间
    cases = {}
    for m in re.finditer(r"case\s+(\d+)\s*:", text):
        cid = int(m.group(1))
        start = m.end()
        nxt = re.search(r"case\s+\d+\s*:", text[start:])
        end = start + nxt.start() if nxt else len(text)
        body = text[start:end]
        arr = re.search(r"new\s+String\s*\[\s*\]\s*\{(.*?)\}\s*;", body, re.S)
        if not arr:
            continue
        lines = join_strings(arr.group(1))
        # 去掉纯空行句（原版有 "" 占位）
        cases[cid] = lines

    cases = {k: v for k, v in sorted(cases.items()) if v}

    out = []
    out.append("//")
    out.append("//  DialogueTable.swift")
    out.append("//  由 tools/gen_dialogue.py 从 DialoguesBean.java 自动抽取，请勿手改。")
    out.append("//  原版共 %d 段对话、%d 句。" % (len(cases), sum(len(v) for v in cases.values())))
    out.append("//")
    out.append("")
    out.append("import Foundation")
    out.append("")
    out.append("enum DialogueTable {")
    out.append("    static let all: [Int: [String]] = [")
    for cid, lines in cases.items():
        out.append("        %d: [" % cid)
        for line in lines:
            esc = json.dumps(line, ensure_ascii=False)
            out.append("            %s," % esc)
        out.append("        ],")
    out.append("    ]")
    out.append("")
    out.append("    static func lines(_ id: Int) -> [String] {")
    out.append("        all[id] ?? []")
    out.append("    }")
    out.append("}")
    out.append("")

    with open(OUT, "w", encoding="utf-8") as f:
        f.write("\n".join(out))

    print("生成 %s" % OUT)
    for cid, lines in cases.items():
        chars = sum(len(x) for x in lines)
        print("  case %-3d %2d 句 %4d 字" % (cid, len(lines), chars))
    print("合计 %d 段 / %d 句" % (len(cases), sum(len(v) for v in cases.values())))


if __name__ == "__main__":
    main()
