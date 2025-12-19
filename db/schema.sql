-- 驾照考试系统数据库建表脚本 (MySQL)
-- 说明：可一键执行：
--   mysql -u root -p < db/schema.sql

DROP DATABASE IF EXISTS `driving_exam`;
CREATE DATABASE `driving_exam` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE `driving_exam`;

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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 常用索引根据查询场景再扩展

-- 初始数据：题型
INSERT INTO `question_types` (`code`, `name`) VALUES
('single', '单选题'),
('multi', '多选题'),
('judge', '判断题');

-- 示例：管理员账号（请在生产环境更换密码）
INSERT INTO `users` (`username`, `password_hash`, `nickname`, `role`) VALUES
('admin', 'change_me', '管理员', 'admin');

-- 完成
COMMIT;
