#!/usr/bin/env python3
"""
从 Word (.docx) 文档解析题库并导入数据库

支持的题目格式（常见）：
  1. 题目行以数字开头，如 "1. 下面哪项是交通信号？"
  2. 选项以 A., B., C., D. 或 A)、A、 等形式开始
  3. 答案行包含关键词："答案"、"正确答案"、"参考答案"

用法示例：
  python scripts/import_from_word.py --file data/questions.docx --host 127.0.0.1 --user root --password pwd

依赖：python-docx, pymysql
  pip install python-docx pymysql

此脚本使用较宽松的启发式解析，无法覆盖所有格式。请在解析后手动抽查。
"""
import re
import argparse
import pymysql
from docx import Document
from typing import List, Tuple


def split_blocks(paragraphs: List[str]) -> List[List[str]]:
    """将段落拆成题目块，按数字编号开头的新段落开始新的题目块"""
    blocks = []
    current = []
    q_re = re.compile(r'^\s*\d+[\.、\)]')
    for p in paragraphs:
        txt = p.strip()
        if not txt:
            # 空行作为块分隔符
            if current:
                blocks.append(current)
                current = []
            continue
        if q_re.match(txt):
            if current:
                blocks.append(current)
            current = [txt]
        else:
            if current:
                current.append(txt)
            else:
                # 如果文档没有编号但含题目/选项，尝试合并到当前
                current = [txt]
    if current:
        blocks.append(current)
    return blocks


def parse_block(block: List[str]) -> Tuple[str, List[Tuple[str,str]], List[str], str]:
    """解析单个题目块，返回 (stem, options[(key,text)], answers, analysis)"""
    stem_lines = []
    options = []
    answers = []
    analysis = ''

    # 选项正则
    opt_re = re.compile(r'^\s*([A-DＡ-Ｄ])(?:[\.、\)）\s:-]+)?\s*(.*)$')
    ans_re = re.compile(r'答案[:：\s]*(.*)', re.I)

    for line in block:
        m = opt_re.match(line)
        if m:
            key = m.group(1).upper()
            text = m.group(2).strip()
            options.append((key, text))
            continue
        ma = ans_re.search(line)
        if ma:
            ans_text = ma.group(1).strip()
            # 提取字母答案
            akeys = re.findall(r'[A-D]', ans_text.upper())
            if akeys:
                answers = akeys
            else:
                # 可能为文字（对/错）
                answers = [ans_text]
            continue
        # 如果包含“解析”或“解析：”则后续算解析
        if line.startswith('解析') or line.startswith('解析：') or line.startswith('说明'):
            # remove leading label
            analysis = re.sub(r'^(解析[:：\s]*)', '', line).strip()
            continue
        # 默认加入题干
        stem_lines.append(line)

    stem = ' '.join(stem_lines).strip()
    return stem, options, answers, analysis


def insert_into_db(conn, parsed):
    cur = conn.cursor()
    for rec in parsed:
        stem, options, answers, analysis = rec
        # default to single
        cur.execute("SELECT id FROM question_types WHERE code='single'")
        r = cur.fetchone()
        if r:
            type_id = r[0]
        else:
            cur.execute("INSERT INTO question_types (code,name) VALUES (%s,%s)", ('single','单选题'))
            type_id = cur.lastrowid

        cur.execute("INSERT INTO questions (type_id,subject,stem,analysis,score,difficulty) VALUES (%s,%s,%s,%s,%s,%s)",
                    (type_id, 1, stem, analysis or '', 1.0, 1))
        qid = cur.lastrowid
        for key, text in options:
            is_correct = 1 if key in answers else 0
            cur.execute("INSERT INTO question_options (question_id,option_key,content,is_correct) VALUES (%s,%s,%s,%s)",
                        (qid, key, text, is_correct))
    conn.commit()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--file', required=True, help='输入 .docx 文件路径')
    parser.add_argument('--host', default='127.0.0.1')
    parser.add_argument('--port', default=3306, type=int)
    parser.add_argument('--user', default='root')
    parser.add_argument('--password', default='')
    parser.add_argument('--database', default='driving_exam')
    args = parser.parse_args()

    doc = Document(args.file)
    paras = [p.text for p in doc.paragraphs]
    blocks = split_blocks(paras)
    parsed = []
    for b in blocks:
        stem, options, answers, analysis = parse_block(b)
        parsed.append((stem, options, answers, analysis))

    # 连接数据库并插入
    conn = pymysql.connect(host=args.host, port=args.port, user=args.user, password=args.password, db=args.database, charset='utf8mb4')
    try:
        insert_into_db(conn, parsed)
        print(f'Inserted {len(parsed)} questions (approx).')
    finally:
        conn.close()


if __name__ == '__main__':
    main()
