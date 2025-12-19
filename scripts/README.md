批量导入题库脚本说明

文件：scripts/import_questions.py
语言：Python 3
依赖：pandas, pymysql

安装依赖：
  pip install pandas pymysql openpyxl

用法示例：
  python scripts/import_questions.py --host 127.0.0.1 --port 3306 --user root --password yourpw --database driving_exam --file data/questions.xlsx

输入表格建议列（表头）:
  type | subject | stem | option_a | option_b | option_c | option_d | answer | analysis | score | difficulty | image_url

注意事项：
- 在运行前请先执行 `db/schema.sql` 创建数据库与表结构；
- 脚本支持 Excel (.xls/.xlsx) 和 CSV；
- 答案格式支持单选如 "B" 或多选如 "A,B"；
- 该脚本会在数据库中自动创建缺失的题型记录；
- 为避免大量事务导致内存或锁问题，脚本以批次提交（参数 --batch 控制）。

Word (.docx) 支持：
  如果题库为 Word 文档，可使用 `scripts/import_from_word.py`：
    pip install python-docx pymysql
    python scripts/import_from_word.py --file data/questions.docx --host 127.0.0.1 --user root --password yourpw

注意：Word 解析使用启发式规则，可能需要手工校对导入结果。
