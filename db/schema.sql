-- 驾照考试系统数据库建表脚本 (MySQL)
-- 说明：可一键执行：
--   mysql -u root -p < db/schema.sql

-- 使用说明：在支持 MySQL 客户端的环境下执行：
--   mysql -u root -p < db/schema.sql
-- 或在 PowerShell 下：
--   Get-Content db/schema.sql | mysql -u root -p

-- 为了保证脚本可以在不同环境反复执行，先关闭外键检查与严格模式影响（仅在会话内）
SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS;
SET FOREIGN_KEY_CHECKS=0;

DROP DATABASE IF EXISTS `driving_exam`;
CREATE DATABASE `driving_exam` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE `driving_exam`;

-- 推荐显示指定字符集和排序规则
SET NAMES utf8mb4;

-- 用户表
CREATE TABLE `users` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `username` VARCHAR(64) NOT NULL,
  `password_hash` VARCHAR(255) NOT NULL,
  `nickname` VARCHAR(64),
  `email` VARCHAR(128),
  `mobile` VARCHAR(32),
  `role` VARCHAR(32) NOT NULL DEFAULT 'student', -- student/admin
  `status` TINYINT NOT NULL DEFAULT 1, -- 1 active, 0 disabled
  `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `ux_users_username` (`username`),
  KEY `idx_users_role` (`role`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 题型表（单选/多选/判断）
CREATE TABLE `question_types` (
  `id` TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `code` VARCHAR(32) NOT NULL,
  `name` VARCHAR(64) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `ux_question_types_code` (`code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 题目表
CREATE TABLE `questions` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `type_id` TINYINT UNSIGNED NOT NULL,
  `subject` TINYINT UNSIGNED NOT NULL DEFAULT 1, -- 科目 1/4
  `stem` TEXT NOT NULL, -- 题干
  `analysis` TEXT, -- 解析
  `score` DECIMAL(5,2) NOT NULL DEFAULT 1.00,
  `difficulty` TINYINT UNSIGNED NOT NULL DEFAULT 1, -- 1 easy,2 medium,3 hard
  `image_url` VARCHAR(512),
  `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_questions_type` (`type_id`),
  KEY `idx_questions_subject` (`subject`),
  CONSTRAINT `fk_questions_type` FOREIGN KEY (`type_id`) REFERENCES `question_types` (`id`) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 选项表（用于单选/多选）
CREATE TABLE `question_options` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `question_id` BIGINT UNSIGNED NOT NULL,
  `option_key` VARCHAR(4) NOT NULL, -- A,B,C,D
  `content` TEXT NOT NULL,
  `is_correct` TINYINT(1) NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  KEY `idx_qo_question` (`question_id`),
  CONSTRAINT `fk_qo_question` FOREIGN KEY (`question_id`) REFERENCES `questions` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 试卷/考试配置表
CREATE TABLE `exam_papers` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `title` VARCHAR(255) NOT NULL,
  `description` TEXT,
  `subject` TINYINT UNSIGNED NOT NULL DEFAULT 1,
  `total_score` DECIMAL(7,2) NOT NULL DEFAULT 0,
  `duration_minutes` INT UNSIGNED DEFAULT 0, -- 0表示不限时
  `is_random` TINYINT(1) NOT NULL DEFAULT 0, -- 是否随机组卷
  `created_by` BIGINT UNSIGNED,
  `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_exam_papers_subject` (`subject`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 试卷-题目关联
CREATE TABLE `exam_paper_questions` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `exam_paper_id` BIGINT UNSIGNED NOT NULL,
  `question_id` BIGINT UNSIGNED NOT NULL,
  `ord` INT UNSIGNED NOT NULL DEFAULT 0,
  `score` DECIMAL(5,2) DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_epq_exam` (`exam_paper_id`),
  KEY `idx_epq_question` (`question_id`),
  CONSTRAINT `fk_epq_exam` FOREIGN KEY (`exam_paper_id`) REFERENCES `exam_papers` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_epq_question` FOREIGN KEY (`question_id`) REFERENCES `questions` (`id`) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 考试记录（一次考试）
CREATE TABLE `exam_records` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `user_id` BIGINT UNSIGNED NOT NULL,
  `exam_paper_id` BIGINT UNSIGNED,
  `score` DECIMAL(7,2) NOT NULL DEFAULT 0,
  `passed` TINYINT(1) NOT NULL DEFAULT 0,
  `start_at` DATETIME,
  `end_at` DATETIME,
  `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_exam_records_user` (`user_id`),
  KEY `idx_exam_records_time` (`created_at`),
  CONSTRAINT `fk_exam_records_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_exam_records_paper` FOREIGN KEY (`exam_paper_id`) REFERENCES `exam_papers` (`id`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 考试记录明细（某次考试的每道题答题情况）
CREATE TABLE `exam_record_details` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `exam_record_id` BIGINT UNSIGNED NOT NULL,
  `question_id` BIGINT UNSIGNED NOT NULL,
  `answer` TEXT, -- 存放用户选择的选项键（如"A"或"A,B"）或判断答案
  `is_correct` TINYINT(1) NOT NULL DEFAULT 0,
  `score_obtained` DECIMAL(5,2) NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  KEY `idx_erd_record` (`exam_record_id`),
  CONSTRAINT `fk_erd_record` FOREIGN KEY (`exam_record_id`) REFERENCES `exam_records` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_erd_question` FOREIGN KEY (`question_id`) REFERENCES `questions` (`id`) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 错题本（可按用户记录或从 exam_record_details 标记）
CREATE TABLE `wrong_questions` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `user_id` BIGINT UNSIGNED NOT NULL,
  `question_id` BIGINT UNSIGNED NOT NULL,
  `last_wrong_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `wrong_count` INT UNSIGNED NOT NULL DEFAULT 1,
  PRIMARY KEY (`id`),
  UNIQUE KEY `ux_wrong_user_question` (`user_id`,`question_id`),
  CONSTRAINT `fk_wrong_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_wrong_question` FOREIGN KEY (`question_id`) REFERENCES `questions` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 常用索引根据查询场景再扩展

-- 初始数据：题型
INSERT INTO `question_types` (`code`, `name`) VALUES
('single', '单选题'),
('multi', '多选题'),
('judge', '判断题');

-- 示例：管理员账号（请在生产环境更换密码）
-- 注意：请在部署时使用安全的哈希密码（例如 bcrypt/argon2）。这里为占位字符串，部署后请修改。
INSERT INTO `users` (`username`, `password_hash`, `nickname`, `role`) VALUES
('admin', 'change_me', '管理员', 'admin');

-- 示例题目与选项（用于快速验证数据库结构与接口）
INSERT INTO `questions` (`type_id`,`subject`,`stem`,`analysis`,`score`,`difficulty`) VALUES
(1, 1, '示例：下面哪项属于交通信号？', '交通信号包括灯光、标志等。', 1.00, 1);
SET @qid = LAST_INSERT_ID();
INSERT INTO `question_options` (`question_id`,`option_key`,`content`,`is_correct`) VALUES
(@qid,'A','车速表',0),
(@qid,'B','交通信号灯',1),
(@qid,'C','车轮',0),
(@qid,'D','后视镜',0);

-- 示例试卷
INSERT INTO `exam_papers` (`title`,`description`,`subject`,`total_score`,`duration_minutes`,`is_random`) VALUES
('示例试卷','用于验证的示例试卷',1,1.00,30,0);
SET @pid = LAST_INSERT_ID();
INSERT INTO `exam_paper_questions` (`exam_paper_id`,`question_id`,`ord`,`score`) VALUES
(@pid, @qid, 1, 1.00);

-- 完成
-- 常用视图，方便查询（便于 Web 层快速查询）
-- 1) 题目 + 题型名称
CREATE OR REPLACE VIEW `v_question_with_type` AS
SELECT q.id,
       qt.name AS type_name,
       qt.code AS type_code,
       q.subject,
       q.stem,
       q.analysis,
       q.score,
       q.difficulty,
       q.image_url
FROM questions q
LEFT JOIN question_types qt ON q.type_id = qt.id;

-- 2) 考试记录汇总：用户名、考试时间、分数
CREATE OR REPLACE VIEW `v_exam_record_summary` AS
SELECT er.id AS exam_record_id,
       u.id AS user_id,
       u.username,
       u.nickname,
       er.exam_paper_id,
       ep.title AS exam_title,
       er.score,
       er.passed,
       er.start_at,
       er.end_at,
       er.created_at
FROM exam_records er
LEFT JOIN users u ON er.user_id = u.id
LEFT JOIN exam_papers ep ON er.exam_paper_id = ep.id;

-- 3) 某用户的错题列表（含题干与统计）
CREATE OR REPLACE VIEW `v_user_wrong_questions` AS
SELECT w.id AS wrong_id,
       w.user_id,
       u.username,
       w.question_id,
       q.stem,
       q.analysis,
       w.last_wrong_at,
       w.wrong_count
FROM wrong_questions w
LEFT JOIN users u ON w.user_id = u.id
LEFT JOIN questions q ON w.question_id = q.id;

-- 恢复外键检查为原值
SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS;

COMMIT;
