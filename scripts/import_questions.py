#!/usr/bin/env python3
"""
批量导入题库脚本（支持 Excel/CSV 格式的题库）

用法示例：
  python scripts/import_questions.py \
    --host 127.0.0.1 --port 3306 --user root --password pwd \
    --database driving_exam --file data/questions.xlsx

要求：先在目标 MySQL 中执行 `db/schema.sql` 创建表结构。

支持的输入表格字段（建议表头）:
  type | subject | stem | option_a | option_b | option_c | option_d | answer | analysis | score | difficulty | image_url

备注：answer 可为单选如 "B" 或多选如 "A,B"。题型可使用 code （single/multi/judge）或中文（单选/多选/判断）。
"""
import argparse
import sys
import pymysql
import pandas as pd
from typing import List


TYPE_MAP = {
    '单选': 'single', '多选': 'multi', '判断': 'judge',
    'single': 'single', 'multi': 'multi', 'judge': 'judge'
}


def get_or_create_qtype(cur, code: str, name: str = None) -> int:
    cur.execute("SELECT id FROM question_types WHERE code=%s", (code,))
    r = cur.fetchone()
    if r:
        return r[0]
    if name is None:
        name = code
    cur.execute("INSERT INTO question_types (code,name) VALUES (%s,%s)", (code, name))
    return cur.lastrowid


def insert_question(cur, q: dict) -> int:
    sql = ("INSERT INTO questions (type_id,subject,stem,analysis,score,difficulty,image_url) "
           "VALUES (%s,%s,%s,%s,%s,%s,%s)")
    cur.execute(sql, (
        q.get('type_id'), q.get('subject', 1), q.get('stem'), q.get('analysis'),
        q.get('score', 1.0), q.get('difficulty', 1), q.get('image_url')
    ))
    return cur.lastrowid


def insert_options(cur, qid: int, options: List[tuple], answer_keys: List[str]):
    # options: list of (key, text)
    sql = "INSERT INTO question_options (question_id, option_key, content, is_correct) VALUES (%s,%s,%s,%s)"
    for key, text in options:
        is_correct = 1 if key in answer_keys else 0
        cur.execute(sql, (qid, key, text, is_correct))


def normalize_answer(a: str) -> List[str]:
    if pd.isna(a):
        return []
    if isinstance(a, (int, float)):
        a = str(a)
    a = a.strip()
    if not a:
        return []
    return [x.strip().upper() for x in a.replace('，',',').split(',') if x.strip()]


def parse_dataframe(df: pd.DataFrame) -> List[dict]:
    records = []
    for _, row in df.iterrows():
        rec = {}
        t = str(row.get('type') or row.get('题型') or '')
        t = t.strip()
        type_code = TYPE_MAP.get(t, t) if t else 'single'
        rec['type_code'] = type_code
        rec['subject'] = int(row.get('subject') if not pd.isna(row.get('subject')) else (row.get('科目') if not pd.isna(row.get('科目')) else 1))
        rec['stem'] = row.get('stem') or row.get('题干') or ''
        rec['analysis'] = row.get('analysis') or row.get('解析') or ''
        rec['score'] = float(row.get('score')) if not pd.isna(row.get('score')) else 1.0
        rec['difficulty'] = int(row.get('difficulty')) if not pd.isna(row.get('difficulty')) else 1
        rec['image_url'] = row.get('image_url') if not pd.isna(row.get('image_url')) else None
        # collect options
        options = []
        for k, col in [('A','option_a'), ('B','option_b'), ('C','option_c'), ('D','option_d')]:
            val = row.get(col) or row.get(col.upper()) or row.get(col.replace('_',''))
            if not pd.isna(val) and str(val).strip():
                options.append((k, str(val).strip()))
        # also support columns named 'A','B','C','D'
        for k in ['A','B','C','D']:
            if not any(k==x[0] for x in options):
                val = row.get(k)
                if not pd.isna(val) and str(val).strip():
                    options.append((k, str(val).strip()))
        rec['options'] = options
        rec['answer'] = normalize_answer(row.get('answer') or row.get('正确答案') or '')
        records.append(rec)
    return records


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--host', default='127.0.0.1')
    parser.add_argument('--port', default=3306, type=int)
    parser.add_argument('--user', default='root')
    parser.add_argument('--password', default='')
    parser.add_argument('--database', default='driving_exam')
    parser.add_argument('--file', required=True, help='输入文件，支持 .xlsx .xls .csv')
    parser.add_argument('--sheet', default=0, help='Excel sheet 名称或索引，默认第一个')
    parser.add_argument('--batch', default=100, type=int, help='每批提交行数')
    args = parser.parse_args()

    # read file
    f = args.file
    if f.lower().endswith('.csv'):
        df = pd.read_csv(f, dtype=str)
    elif f.lower().endswith(('.xls', '.xlsx')):
        df = pd.read_excel(f, sheet_name=args.sheet, dtype=str)
    else:
        print('Unsupported file type. Supported: .csv, .xls, .xlsx')
        sys.exit(2)

    df = df.fillna('')
    records = parse_dataframe(df)
    if not records:
        print('No records parsed from file')
        sys.exit(1)

    conn = pymysql.connect(host=args.host, port=args.port, user=args.user, password=args.password, db=args.database, charset='utf8mb4')
    try:
        cur = conn.cursor()
        inserted = 0
        for rec in records:
            # ensure question type
            qcode = rec['type_code']
            qname = qcode
            type_id = get_or_create_qtype(cur, qcode, qname)
            rec['type_id'] = type_id
            qid = insert_question(cur, rec)
            if rec['options']:
                insert_options(cur, qid, rec['options'], rec['answer'])
            inserted += 1
            if inserted % args.batch == 0:
                conn.commit()
                print(f'Committed {inserted} records')
        conn.commit()

        # 简单验证：统计行数与随机抽查
        cur.execute('SELECT COUNT(*) FROM questions')
        total = cur.fetchone()[0]
        print(f'Total questions in DB: {total}')
        cur.execute('SELECT id, type_id, subject, stem FROM questions ORDER BY RAND() LIMIT 5')
        samples = cur.fetchall()
        print('Sample questions:')
        for s in samples:
            print('-', s[0], 'type_id=', s[1], 'subject=', s[2], '\n  ', s[3][:120].replace('\n',' '))

    finally:
        conn.close()


if __name__ == '__main__':
    main()
