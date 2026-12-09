-- MySQL dump 10.13  Distrib 8.0.46, for Win64 (x86_64)
--
-- Host: 127.0.0.1    Database: ghdnt
-- ------------------------------------------------------
-- Server version	8.0.46

/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!50503 SET NAMES utf8mb4 */;
/*!40103 SET @OLD_TIME_ZONE=@@TIME_ZONE */;
/*!40103 SET TIME_ZONE='+00:00' */;
/*!40014 SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0 */;
/*!40014 SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0 */;
/*!40101 SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO' */;
/*!40111 SET @OLD_SQL_NOTES=@@SQL_NOTES, SQL_NOTES=0 */;

--
-- Current Database: `ghdnt`
--

CREATE DATABASE /*!32312 IF NOT EXISTS*/ `ghdnt` /*!40100 DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci */ /*!80016 DEFAULT ENCRYPTION='N' */;

USE `ghdnt`;

--
-- Table structure for table `account_status_history`
--

DROP TABLE IF EXISTS `account_status_history`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `account_status_history` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `user_id` bigint unsigned NOT NULL,
  `changed_by_user_id` bigint unsigned NOT NULL,
  `old_status` enum('active','disabled') NOT NULL,
  `new_status` enum('active','disabled') NOT NULL,
  `reason` varchar(500) NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_account_status_user_time` (`user_id`,`created_at`),
  KEY `fk_account_status_actor` (`changed_by_user_id`),
  CONSTRAINT `fk_account_status_actor` FOREIGN KEY (`changed_by_user_id`) REFERENCES `users` (`id`) ON DELETE RESTRICT,
  CONSTRAINT `fk_account_status_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `account_status_history`
--

LOCK TABLES `account_status_history` WRITE;
/*!40000 ALTER TABLE `account_status_history` DISABLE KEYS */;
/*!40000 ALTER TABLE `account_status_history` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `addresses`
--

DROP TABLE IF EXISTS `addresses`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `addresses` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `user_id` bigint unsigned NOT NULL,
  `label` varchar(80) NOT NULL,
  `contact_name` varchar(120) NOT NULL,
  `contact_phone` varchar(24) NOT NULL,
  `address_line` varchar(255) NOT NULL,
  `ward` varchar(100) DEFAULT NULL,
  `district` varchar(100) DEFAULT NULL,
  `city` varchar(100) NOT NULL,
  `note` varchar(500) DEFAULT NULL,
  `latitude` decimal(10,7) DEFAULT NULL,
  `longitude` decimal(10,7) DEFAULT NULL,
  `is_default` tinyint(1) NOT NULL DEFAULT '0',
  PRIMARY KEY (`id`),
  KEY `user_id` (`user_id`),
  CONSTRAINT `addresses_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=12 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `addresses`
--

LOCK TABLES `addresses` WRITE;
/*!40000 ALTER TABLE `addresses` DISABLE KEYS */;
INSERT INTO `addresses` VALUES (1,1,'Nhà','Nguyễn Minh An','0900000002','12 Nguyễn Huệ','Bến Nghé','Quận 1','TP. Hồ Chí Minh',NULL,NULL,NULL,1),(2,9,'Nhà','le hoang vy','0837333333','344 an lạc','Xã Đồng Văn',NULL,'Tỉnh Tuyên Quang','kos',NULL,NULL,1),(3,1,'Nhà','Nguyễn Minh An','0900000002','12 Nguyễn Huệ','Bến Nghé','Quận 1','TP. Hồ Chí Minh',NULL,10.7736000,106.7030000,1),(4,15,'Nhà','vyle','122211111','wwwww','Xã Tả Lèng',NULL,'Tỉnh Lai Châu','ok',NULL,NULL,1),(5,16,'Nhà','Le Thanh Hoai','034568908','An sơn 25','Phường Bình Dương',NULL,'Thành phố Hồ Chí Minh',NULL,NULL,NULL,1),(6,17,'Nhà','Le Hoàng vy','098797777','An sơn 25','Phường Bình Dương',NULL,'Thành phố Hồ Chí Minh',NULL,NULL,NULL,1),(7,18,'Nhà','vyle','12345678','11','Phường Chánh Hiệp',NULL,'Thành phố Hồ Chí Minh',NULL,NULL,NULL,1),(8,19,'Nhà','by','12345678','1111','Phường Bình Dương',NULL,'Thành phố Hồ Chí Minh',NULL,NULL,NULL,1),(9,20,'Nhà','vy','111111111','đ','Xã Đăk Ơ',NULL,'Thành phố Đồng Nai','đ',NULL,NULL,1),(10,22,'Nhà','vy','111111111','đ','Xã Đăk Ơ',NULL,'Thành phố Đồng Nai','đ',NULL,NULL,1),(11,26,'Cửa hàng','Nâu food','0869990493','256, Xã Tân Thủy, Tỉnh Vĩnh Long','Xã Tân Thủy',NULL,'Tỉnh Vĩnh Long','Danh mục: Đồ ăn & Nước uống',NULL,NULL,1);
/*!40000 ALTER TABLE `addresses` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `admin_totp`
--

DROP TABLE IF EXISTS `admin_totp`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `admin_totp` (
  `user_id` bigint unsigned NOT NULL,
  `secret_encrypted` varchar(128) DEFAULT NULL,
  `pending_encrypted` varchar(128) DEFAULT NULL,
  `pending_session_id` char(36) DEFAULT NULL,
  `pending_expires_at` datetime DEFAULT NULL,
  `last_counter` bigint unsigned DEFAULT NULL,
  PRIMARY KEY (`user_id`),
  CONSTRAINT `fk_admin_totp_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `admin_totp`
--

LOCK TABLES `admin_totp` WRITE;
/*!40000 ALTER TABLE `admin_totp` DISABLE KEYS */;
INSERT INTO `admin_totp` VALUES (25,'Vox_1BRv99MVsI6BVYHxmhJAT0W3AOXUaPimVeX12j0RyZTr5FgBsnUlGricS0Lg',NULL,NULL,NULL,59894616);
/*!40000 ALTER TABLE `admin_totp` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `auth_sessions`
--

DROP TABLE IF EXISTS `auth_sessions`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `auth_sessions` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `token_id` char(36) NOT NULL,
  `user_id` bigint unsigned NOT NULL,
  `expires_at` datetime NOT NULL,
  `revoked_at` datetime DEFAULT NULL,
  `last_used_at` datetime DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `user_agent` varchar(255) DEFAULT NULL,
  `ip_address` varchar(45) DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `token_id` (`token_id`),
  KEY `idx_auth_sessions_user_active` (`user_id`,`revoked_at`,`expires_at`),
  CONSTRAINT `fk_auth_session_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=121 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `auth_sessions`
--

LOCK TABLES `auth_sessions` WRITE;
/*!40000 ALTER TABLE `auth_sessions` DISABLE KEYS */;
INSERT INTO `auth_sessions` VALUES (1,'8dd17663-fb3a-4c49-b4b2-00e437f11ddb',1,'2026-10-27 14:21:05','2026-10-27 13:27:34','2026-10-27 13:21:06','2026-10-27 06:21:05',NULL,NULL),(2,'a1222e2d-8ec9-43ee-b011-8dc9e3016f09',1,'2026-10-27 14:21:13','2026-10-27 13:21:13','2026-10-27 13:21:13','2026-10-27 06:21:13',NULL,NULL),(3,'2f0a4676-d408-46e4-830b-5eef7b7f7624',1,'2026-10-27 14:27:23','2026-10-27 13:27:34','2026-10-27 13:27:23','2026-10-27 06:27:23',NULL,NULL),(4,'a017e5ae-3006-4e12-a40f-ca7d8f5c76a1',1,'2026-10-27 14:27:34','2026-10-27 13:27:34','2026-10-27 13:27:34','2026-10-27 06:27:34',NULL,NULL),(5,'675327a6-bd2d-4b3b-82c7-681a2588856d',1,'2026-10-27 14:27:44','2026-10-27 13:27:44','2026-10-27 13:27:44','2026-10-27 06:27:44',NULL,NULL),(6,'843d78a7-dedd-4080-9cda-00d130d98e62',1,'2026-10-27 14:28:23','2026-10-27 13:28:23','2026-10-27 13:28:23','2026-10-27 06:28:23',NULL,NULL),(7,'b9b7335b-aa80-495d-ba69-6b7ad6bd4680',1,'2026-10-27 14:28:45','2026-10-27 13:28:45','2026-10-27 13:28:45','2026-10-27 06:28:45',NULL,NULL),(8,'bee108cb-6c7f-40b3-a288-b9ac60a6e5f5',9,'2026-10-27 17:02:02',NULL,'2026-10-27 16:25:39','2026-10-27 09:02:02',NULL,NULL),(9,'c5972ebe-746c-45a7-a288-70a10ec04349',4,'2026-10-28 18:22:37','2026-10-28 17:23:40','2026-10-28 17:23:40','2026-10-28 10:22:37',NULL,NULL),(10,'2f409167-a540-4a29-b51a-138ee64530be',9,'2026-10-28 18:23:57',NULL,'2026-10-28 17:24:06','2026-10-28 10:23:57',NULL,NULL),(11,'18140356-ccd4-4408-be9e-3fdcfd1af2c1',1,'2026-10-28 21:33:24','2026-10-28 20:33:24','2026-10-28 20:33:24','2026-10-28 13:33:24',NULL,NULL),(12,'79c4af39-6077-4f4c-a80b-5aceb4d55674',1,'2026-10-28 21:41:13','2026-10-28 20:41:13','2026-10-28 20:41:13','2026-10-28 13:41:13',NULL,NULL),(13,'9581b088-d79c-4434-b79b-52d2821d8459',9,'2026-10-28 22:07:51','2026-10-28 21:08:38','2026-10-28 21:08:38','2026-10-28 14:07:51',NULL,NULL),(14,'9bc49156-1dee-4e2e-b10c-42137c513ef5',4,'2026-10-28 22:08:58','2026-10-28 21:09:06','2026-10-28 21:09:06','2026-10-28 14:08:58',NULL,NULL),(15,'ed2f2efd-833a-4b37-9638-2f3d8420afd8',5,'2026-10-28 22:10:05',NULL,'2026-10-28 21:10:11','2026-10-28 14:10:05',NULL,NULL),(16,'03ae917b-cab7-4866-b165-601d4a1ebcf3',9,'2026-10-29 12:03:15',NULL,NULL,'2026-10-29 04:03:15',NULL,NULL),(17,'cfbb6645-cd9f-4f77-8a02-e305aef2ccd6',9,'2026-10-29 17:26:54','2026-10-29 16:27:22','2026-10-29 16:27:22','2026-10-29 09:26:54',NULL,NULL),(18,'fb52dbb8-f446-4255-ad24-4d402f145fc2',4,'2026-10-29 17:27:51','2026-10-29 16:28:27','2026-10-29 16:28:27','2026-10-29 09:27:51',NULL,NULL),(19,'c646e81c-13e2-48c3-86d4-1a899c016f1c',9,'2026-10-29 17:30:18','2026-10-29 17:03:45','2026-10-29 17:03:45','2026-10-29 09:30:18',NULL,NULL),(20,'80bf5ab1-c182-4388-8509-285ed2676095',9,'2026-10-29 18:03:14',NULL,'2026-10-29 17:04:38','2026-10-29 10:03:14',NULL,NULL),(21,'5882c3bf-01fb-4998-9574-d8ed41da0fce',4,'2026-10-29 18:04:04',NULL,'2026-10-29 17:04:05','2026-10-29 10:04:04',NULL,NULL),(22,'5a597737-5a1f-4a48-a8f4-ea0522d2015c',15,'2026-10-29 18:23:12',NULL,'2026-10-29 17:26:53','2026-10-29 10:23:12',NULL,NULL),(23,'f800fb0a-a5f2-4077-9646-e6b1413ff296',9,'2026-10-29 20:49:57',NULL,'2026-10-29 19:50:26','2026-10-29 12:49:57',NULL,NULL),(24,'39c9fd7c-e4d5-47f1-9eb5-351294e72e91',9,'2026-10-29 21:16:55',NULL,'2026-10-29 20:17:13','2026-10-29 13:16:55',NULL,NULL),(25,'fe5a3429-b1a0-4fbe-9ad0-7115ebe114d5',16,'2026-11-27 18:39:49','2026-11-27 17:40:52','2026-11-27 17:40:52','2026-11-27 10:39:49',NULL,NULL),(26,'75d36a2e-3f2e-4846-8f3a-d81785ba38b1',5,'2026-11-27 18:41:32','2026-11-27 17:44:04','2026-11-27 17:44:04','2026-11-27 10:41:32',NULL,NULL),(27,'abedfbeb-2558-4c0f-933d-5840192557d7',16,'2026-11-27 18:44:32',NULL,NULL,'2026-11-27 10:44:32',NULL,NULL),(28,'9cf1e2df-55c9-4be6-b753-a3122e3ee695',16,'2026-11-27 18:44:33',NULL,NULL,'2026-11-27 10:44:33',NULL,NULL),(29,'6c77fc72-cdf6-4d6b-8f0c-9d57b998f066',16,'2026-11-27 18:44:33','2026-11-27 17:47:55','2026-11-27 17:47:55','2026-11-27 10:44:33',NULL,NULL),(30,'811c9121-920e-4f29-b6f2-327ee933a386',5,'2026-11-27 18:48:15','2026-11-27 17:53:47','2026-11-27 17:53:47','2026-11-27 10:48:15',NULL,NULL),(31,'97b7abbe-7fb1-4de4-893e-2a034edb0b99',16,'2026-11-27 18:53:57',NULL,'2026-11-27 17:54:12','2026-11-27 10:53:57',NULL,NULL),(32,'36964ee4-6d74-4d6e-8899-4a51831e80e3',17,'2026-11-27 20:46:30','2026-11-27 19:47:12','2026-11-27 19:47:12','2026-11-27 12:46:30',NULL,NULL),(33,'496324f9-374a-45bb-a5a2-7b94e1c0c80a',4,'2026-11-27 20:48:21','2026-11-27 19:56:24','2026-11-27 19:56:24','2026-11-27 12:48:21',NULL,NULL),(34,'5d282a4b-8e72-4461-b1e9-2b5f1e18cb73',17,'2026-11-27 20:56:50',NULL,'2026-11-27 19:56:57','2026-11-27 12:56:50',NULL,NULL),(35,'552d3846-8abc-4643-b225-0d9004e12be7',17,'2026-11-27 21:21:34',NULL,'2026-11-27 20:30:12','2026-11-27 13:21:34',NULL,NULL),(36,'99993b8a-33a6-4c1e-aa8d-ccd9d94df543',17,'2026-11-27 22:26:12',NULL,'2026-11-27 21:29:50','2026-11-27 14:26:12',NULL,NULL),(37,'55e0adc6-d56f-485c-8f64-8b7c76e75f07',17,'2026-11-27 22:53:31',NULL,'2026-11-27 22:16:34','2026-11-27 14:53:32',NULL,NULL),(38,'15705fde-7ab5-4474-b5b8-aea5d257805f',17,'2026-11-27 23:24:20',NULL,'2026-11-27 22:32:15','2026-11-27 15:24:20',NULL,NULL),(39,'fc5727bd-cc53-4792-b04b-0b6a2e343927',17,'2026-11-27 23:40:20',NULL,NULL,'2026-11-27 15:40:21',NULL,NULL),(40,'fe06d8af-a7fc-4670-bd0c-7f90a8f9079e',17,'2026-11-27 23:42:15',NULL,'2026-11-27 23:05:35','2026-11-27 15:42:15',NULL,NULL),(41,'cc3885bf-b984-4c3a-b0dc-5d2b6923d5f3',4,'2026-11-28 00:02:33',NULL,'2026-11-27 23:07:58','2026-11-27 16:02:33',NULL,NULL),(42,'f263ec13-f040-4a9a-8fec-c5925d286939',17,'2026-11-28 00:16:56',NULL,'2026-11-27 23:22:16','2026-11-27 16:16:56',NULL,NULL),(43,'63900340-2588-4240-b1c5-9f9804fe00e5',4,'2026-11-28 00:17:08',NULL,'2026-11-27 23:17:09','2026-11-27 16:17:08',NULL,NULL),(44,'61b243ba-405b-48a7-848d-5f037e4011a3',17,'2026-11-28 00:36:01',NULL,'2026-11-27 23:36:50','2026-11-27 16:36:01',NULL,NULL),(45,'7f8fc684-0d31-4b42-8b41-098c5d6e8fb0',4,'2026-11-28 00:36:17',NULL,'2026-11-27 23:37:00','2026-11-27 16:36:17',NULL,NULL),(46,'e29343cb-1a81-47dd-ae2a-cc8a52cabc2f',4,'2026-11-28 00:52:47','2026-11-28 00:09:32','2026-11-28 00:09:32','2026-11-27 16:52:47',NULL,NULL),(47,'245d5871-40c9-4f34-b2bf-a2c9d83a350c',17,'2026-11-28 00:53:04','2026-11-28 00:07:25','2026-11-28 00:07:23','2026-11-27 16:53:04',NULL,NULL),(48,'101b9ccf-648c-4711-9844-ba30c794eb52',18,'2026-11-28 01:08:23',NULL,'2026-11-28 00:09:51','2026-11-27 17:08:23',NULL,NULL),(49,'00112a72-84dd-4857-9f1e-661ef0e22248',1,'2026-11-28 07:53:44','2026-11-28 06:54:38','2026-11-28 06:54:38','2026-11-27 23:53:44',NULL,NULL),(50,'821c3b3b-4d22-4043-bd1e-dda72eeac9cf',4,'2026-11-28 07:53:46',NULL,'2026-11-28 07:50:34','2026-11-27 23:53:46',NULL,NULL),(51,'ffb423b3-9dab-4d2f-aadd-882d02befb2d',17,'2026-11-28 07:54:53','2026-11-28 07:05:58','2026-11-28 07:05:58','2026-11-27 23:54:53',NULL,NULL),(52,'a75028b6-d7bf-4468-b216-c69cb94dbbce',18,'2026-11-28 08:06:22','2026-11-28 07:07:22','2026-11-28 07:07:21','2026-11-28 00:06:22',NULL,NULL),(53,'a4970d20-f45d-40bc-8ee8-65564210f786',19,'2026-11-28 08:08:21','2026-11-28 07:58:12','2026-11-28 07:58:12','2026-11-28 00:08:21',NULL,NULL),(54,'59ea188f-0418-491d-b41a-05a91354472c',5,'2026-11-28 08:34:41',NULL,'2026-11-28 08:00:28','2026-11-28 00:34:41',NULL,NULL),(55,'32651585-5fcd-4d3a-a8a1-178df1613f39',4,'2026-11-28 08:58:44',NULL,'2026-11-28 08:04:12','2026-11-28 00:58:44',NULL,NULL),(56,'92123378-b819-4e19-a7ca-5527e89b03fb',17,'2026-11-28 08:59:14',NULL,'2026-11-28 08:03:54','2026-11-28 00:59:14',NULL,NULL),(57,'d6450430-db74-4751-a734-fa3da4c8754e',20,'2026-12-07 21:07:28',NULL,NULL,'2026-12-07 13:07:28',NULL,NULL),(58,'9015dd79-ae59-4c54-9ae0-69d5e065f892',22,'2026-12-07 21:08:41',NULL,'2026-12-07 20:09:08','2026-12-07 13:08:41',NULL,NULL),(59,'73a04949-3422-49f1-83a3-fbc7a86528c0',20,'2026-12-07 21:55:09','2026-12-07 20:55:33','2026-12-07 20:55:33','2026-12-07 13:55:09',NULL,NULL),(60,'ddcc2b3e-1019-4579-9279-9130064fa952',7,'2026-12-07 21:56:04',NULL,NULL,'2026-12-07 13:56:04',NULL,NULL),(61,'6bf69f65-f103-4132-9910-4b5bac016778',20,'2026-12-07 22:02:47',NULL,'2026-12-07 21:02:50','2026-12-07 14:02:47',NULL,NULL),(62,'a399b9d6-1fe1-4a7a-af8b-15ac59ae283d',20,'2026-12-07 22:08:26',NULL,'2026-12-07 21:08:47','2026-12-07 14:08:26',NULL,NULL),(63,'0a5c370d-4396-4c5e-9d8d-427be6578246',20,'2026-12-07 22:17:56',NULL,'2026-12-07 21:18:41','2026-12-07 14:17:56',NULL,NULL),(64,'cafd72b7-1d8b-4bd1-adeb-54c6cb235d1c',23,'2026-12-09 00:19:45',NULL,'2026-12-09 00:09:11','2026-12-08 16:19:45',NULL,NULL),(65,'11cbfaae-cb36-45de-9715-2f42abdade0f',23,'2026-12-09 01:12:01',NULL,'2026-12-09 00:17:29','2026-12-08 17:12:01',NULL,NULL),(66,'fd3df212-3489-4ad5-ae2b-020233edfcbc',23,'2026-12-09 10:00:07','2026-12-09 09:00:35','2026-12-09 09:00:35','2026-12-09 02:00:07',NULL,NULL),(67,'b9b4d4e6-efc7-4722-944e-133c76778c7c',24,'2026-12-09 10:01:32','2026-12-09 09:01:42','2026-12-09 09:01:42','2026-12-09 02:01:32',NULL,NULL),(68,'dce6bc38-74a8-4d0a-b088-9ac034e12697',25,'2026-12-09 10:05:38','2026-12-09 15:38:56','2026-12-09 09:14:03','2026-12-09 02:05:38',NULL,NULL),(69,'dc66c35c-735d-4115-83cc-87ea1bb7f5d1',25,'2026-12-09 10:14:56','2026-12-09 15:38:56','2026-12-09 09:20:14','2026-12-09 02:14:56',NULL,NULL),(70,'51f0fa7e-01dd-466b-a19f-b8f9b84c8e77',25,'2026-12-09 10:28:22','2026-12-09 09:32:21','2026-12-09 09:32:21','2026-12-09 02:28:22',NULL,NULL),(71,'7840ac50-28fe-4c66-a204-9e7e67bb6072',25,'2026-12-09 10:32:43','2026-12-09 15:38:56','2026-12-09 09:38:03','2026-12-09 02:32:43',NULL,NULL),(72,'5dba8fae-95b4-4921-a8e9-dbee1773d1c9',25,'2026-12-09 10:41:22','2026-12-09 09:41:47','2026-12-09 09:41:47','2026-12-09 02:41:22',NULL,NULL),(73,'220ed70c-ecce-4ca2-b3c4-c968a59b2140',24,'2026-12-09 10:41:58',NULL,'2026-12-09 10:02:52','2026-12-09 02:41:58',NULL,NULL),(74,'871154b0-45df-4b88-b366-66c01ea88c80',23,'2026-12-09 11:08:40',NULL,'2026-12-09 10:15:32','2026-12-09 03:08:40',NULL,NULL),(75,'80f5a8a8-fa73-4471-8550-e47c62a827bd',23,'2026-12-09 11:25:20',NULL,'2026-12-09 10:26:50','2026-12-09 03:25:20',NULL,NULL),(76,'b1e5e00f-8bea-4121-8e1a-b519693a272c',24,'2026-12-09 11:27:58',NULL,'2026-12-09 11:26:29','2026-12-09 03:27:58',NULL,NULL),(77,'46da9d01-fcd4-42f4-822b-14027c80182e',24,'2026-12-09 12:34:02',NULL,'2026-12-09 11:45:15','2026-12-09 04:34:02',NULL,NULL),(78,'48a9085b-cba0-4bbd-9317-51be45323bb6',24,'2026-12-09 13:02:22',NULL,'2026-12-09 12:02:30','2026-12-09 05:02:22',NULL,NULL),(79,'f5fe50d3-a82e-4315-b9de-3533df4739f8',24,'2026-12-09 13:33:00',NULL,'2026-12-09 12:42:27','2026-12-09 05:33:00',NULL,NULL),(80,'e120be63-913a-476b-8883-449d5970b596',24,'2026-12-09 13:52:10',NULL,'2026-12-09 12:59:08','2026-12-09 05:52:10',NULL,NULL),(81,'d1e36a3b-f570-4425-a912-13256bbb72cf',24,'2026-12-09 14:04:40',NULL,'2026-12-09 13:04:49','2026-12-09 06:04:40',NULL,NULL),(82,'d2a7d295-2f46-4ba5-87d0-11b9dcadd7e6',24,'2026-12-09 14:14:43',NULL,'2026-12-09 13:28:04','2026-12-09 06:14:43',NULL,NULL),(83,'7d7bd8cc-cd2b-4cae-afe6-eaaa23cd3d83',24,'2026-12-09 14:29:46',NULL,'2026-12-09 13:43:36','2026-12-09 06:29:46',NULL,NULL),(84,'f5e8c653-5fcc-42aa-aebb-7d824ffe0abe',24,'2026-12-09 14:44:53',NULL,'2026-12-09 13:59:48','2026-12-09 06:44:53',NULL,NULL),(85,'f0a92389-1f26-41ce-ab6a-d5856e8b4903',24,'2026-12-09 15:12:32','2026-12-09 14:19:39','2026-12-09 14:19:39','2026-12-09 07:12:32',NULL,NULL),(86,'92e9379f-ed84-4dae-ad25-9e89817883b8',23,'2026-12-09 15:19:49',NULL,'2026-12-09 14:48:39','2026-12-09 07:19:49',NULL,NULL),(87,'e9d3e572-2f52-404a-aae4-50ff457a5e7d',23,'2026-12-09 15:51:07','2026-12-09 14:51:35','2026-12-09 14:51:35','2026-12-09 07:51:07',NULL,NULL),(88,'b1697738-5f83-43d7-8558-55f95df5b411',25,'2026-12-09 15:51:47','2026-12-09 15:17:59','2026-12-09 15:17:59','2026-12-09 07:51:47',NULL,NULL),(89,'415bf6b8-1ae5-416f-8449-510c6458405d',23,'2026-12-09 16:18:15','2026-12-09 15:38:18','2026-12-09 15:38:18','2026-12-09 08:18:15',NULL,NULL),(90,'0fb7d5f7-2a67-4eef-b389-cd9e68273ea7',24,'2026-12-09 16:26:09','2026-12-09 15:44:14','2026-12-09 15:44:14','2026-12-09 08:26:09',NULL,NULL),(91,'c3cecaba-80e1-4827-acb9-1789e7a6ac10',25,'2026-12-09 16:38:26','2026-12-09 15:39:07','2026-12-09 15:39:07','2026-12-09 08:38:26',NULL,NULL),(92,'a84082c1-5cec-4b58-9969-a23512032fa1',25,'2026-12-09 16:43:34',NULL,'2026-12-09 16:10:03','2026-12-09 08:43:34',NULL,NULL),(93,'7a41bd7a-2f20-4482-802d-f28ff972da75',23,'2026-12-09 16:44:26',NULL,'2026-12-09 16:15:54','2026-12-09 08:44:26',NULL,NULL),(94,'ea8eb610-7180-46a5-b70f-12a448c88855',24,'2026-12-09 20:04:36','2026-12-09 19:04:51','2026-12-09 19:04:51','2026-12-09 12:04:36',NULL,NULL),(95,'ec975c67-daab-45ee-a6c2-7e1c71b39919',26,'2026-12-09 20:10:21',NULL,'2026-12-09 19:12:23','2026-12-09 12:10:21',NULL,NULL),(96,'771936fa-e80e-4945-b553-d424d1bb3373',26,'2026-12-09 20:16:28','2026-12-09 19:18:33','2026-12-09 19:18:33','2026-12-09 12:16:28',NULL,NULL),(97,'b4ccc87d-fa6c-4123-bbc3-f930146ccf29',25,'2026-12-09 20:19:11','2026-12-09 19:19:43','2026-12-09 19:19:43','2026-12-09 12:19:11',NULL,NULL),(98,'e83c1412-91a1-403f-944c-3ca56fa8250b',26,'2026-12-09 20:19:57',NULL,'2026-12-09 19:19:58','2026-12-09 12:19:57',NULL,NULL),(99,'92fd7bfe-9baa-4d8e-a9f2-57b3fdc472bf',26,'2026-12-09 20:27:11','2026-12-09 19:28:24','2026-12-09 19:28:24','2026-12-09 12:27:11',NULL,NULL),(100,'c434c241-7695-442e-9958-f55105faa307',23,'2026-12-09 20:29:09',NULL,'2026-12-09 19:29:23','2026-12-09 12:29:09',NULL,NULL),(101,'2e458220-f5d5-49fe-9cb5-849e75658b9b',23,'2026-12-09 20:39:27','2026-12-09 20:22:00','2026-12-09 20:22:00','2026-12-09 12:39:27',NULL,NULL),(102,'5da0e82e-7a86-4bf6-846c-c8b3068f040f',25,'2026-12-09 21:22:56',NULL,'2026-12-09 20:23:33','2026-12-09 13:22:56',NULL,NULL),(103,'bdbd9b1c-d024-429b-bdea-7273e6740912',24,'2026-12-09 21:59:06',NULL,'2026-12-09 21:18:41','2026-12-09 13:59:06',NULL,NULL),(104,'9c93a02a-10ac-4ac6-b138-6062f665a428',23,'2026-12-09 22:20:40','2026-12-09 21:20:49','2026-12-09 21:20:49','2026-12-09 14:20:40',NULL,NULL),(105,'3a6c64a8-3b77-4599-8fce-d756b8cfad32',24,'2026-12-09 22:21:03',NULL,'2026-12-09 21:42:45','2026-12-09 14:21:03',NULL,NULL),(106,'5f943840-3d93-41d6-bb6b-457476a3fb06',23,'2026-12-09 23:01:54',NULL,'2026-12-09 22:47:30','2026-12-09 15:01:54',NULL,NULL),(107,'359a1275-e3e7-4e9a-bef2-41e72881c42f',24,'2026-12-09 23:32:19',NULL,'2026-12-09 22:46:21','2026-12-09 15:32:19',NULL,NULL),(108,'ff928a8a-d29c-40b7-80cb-ff542f86e3c6',24,'2026-12-09 23:56:32','2026-12-09 23:04:02','2026-12-09 23:04:02','2026-12-09 15:56:32',NULL,NULL),(109,'132d7fe5-ec62-4a1a-b9d5-6152018a5bab',25,'2026-12-10 00:05:03','2026-12-09 23:05:41','2026-12-09 23:05:41','2026-12-09 16:05:03',NULL,NULL),(110,'f47b76e8-477d-48eb-80ff-446179153edd',24,'2026-12-10 00:05:51','2026-12-09 23:30:08','2026-12-09 23:30:08','2026-12-09 16:05:51',NULL,NULL),(111,'5766d8c3-b255-4032-8e29-43b229765ca5',23,'2026-12-10 00:30:17','2026-12-09 23:47:20','2026-12-09 23:47:20','2026-12-09 16:30:17',NULL,NULL),(112,'ec13ca0d-84a7-453e-82fb-76007d2bee65',23,'2026-12-10 00:54:54','2026-12-09 23:57:57','2026-12-09 23:57:57','2026-12-09 16:54:54',NULL,NULL),(113,'b21b07d7-de1a-46b3-9e64-754814687a34',24,'2026-12-10 00:58:09',NULL,'2026-12-10 00:18:25','2026-12-09 16:58:09',NULL,NULL),(114,'46bb9d68-94b7-4701-afee-50b04d1a799e',24,'2026-12-10 01:19:17','2026-12-10 00:21:10','2026-12-10 00:21:10','2026-12-09 17:19:17',NULL,NULL),(115,'176f8067-9830-4c37-9258-728594841c7c',25,'2026-12-10 01:21:56',NULL,'2026-12-10 00:26:03','2026-12-09 17:21:56',NULL,NULL),(116,'09aead19-354c-4659-b7b5-17aeaca9958a',24,'2026-12-10 01:27:21',NULL,'2026-12-10 00:47:06','2026-12-09 17:27:21',NULL,NULL),(117,'8409bc77-0f01-4a1f-a50b-6abcd6087446',25,'2026-12-10 01:28:13',NULL,'2026-12-10 00:42:04','2026-12-09 17:28:13',NULL,NULL),(118,'0e52714d-1d37-4968-9f5e-d75f035394a5',25,'2026-12-10 01:48:11','2026-12-10 00:55:23','2026-12-10 00:55:23','2026-12-09 17:48:11',NULL,NULL),(119,'7e6ee951-b998-496e-8975-bf5294c39566',23,'2026-12-10 01:55:44',NULL,'2026-12-10 01:00:56','2026-12-09 17:55:44',NULL,NULL),(120,'21a28323-f6bc-4a2b-ae7f-272f0f25e8c9',23,'2026-12-10 02:05:22',NULL,'2026-12-10 01:27:40','2026-12-09 18:05:22',NULL,NULL);
/*!40000 ALTER TABLE `auth_sessions` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `business_employees`
--

DROP TABLE IF EXISTS `business_employees`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `business_employees` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `business_id` bigint unsigned NOT NULL,
  `user_id` bigint unsigned NOT NULL,
  `permission_level` enum('order_create','order_manage','business_admin') NOT NULL DEFAULT 'order_create',
  `status` enum('active','disabled') NOT NULL DEFAULT 'active',
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_business_employee` (`business_id`,`user_id`),
  KEY `user_id` (`user_id`),
  CONSTRAINT `business_employees_ibfk_1` FOREIGN KEY (`business_id`) REFERENCES `businesses` (`id`),
  CONSTRAINT `business_employees_ibfk_2` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=3 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `business_employees`
--

LOCK TABLES `business_employees` WRITE;
/*!40000 ALTER TABLE `business_employees` DISABLE KEYS */;
INSERT INTO `business_employees` VALUES (1,1,3,'order_create','active','2026-10-26 01:25:11','2026-10-27 06:13:58');
/*!40000 ALTER TABLE `business_employees` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `business_products`
--

DROP TABLE IF EXISTS `business_products`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `business_products` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `business_id` bigint unsigned NOT NULL,
  `name` varchar(180) COLLATE utf8mb4_unicode_ci NOT NULL,
  `category` varchar(60) COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'general',
  `price` decimal(12,2) NOT NULL DEFAULT '0.00',
  `stock` int NOT NULL DEFAULT '99',
  `description` text COLLATE utf8mb4_unicode_ci,
  `image_url` varchar(500) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `is_available` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_business_products_business` (`business_id`,`is_available`),
  CONSTRAINT `fk_business_products_business` FOREIGN KEY (`business_id`) REFERENCES `businesses` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=2 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `business_products`
--

LOCK TABLES `business_products` WRITE;
/*!40000 ALTER TABLE `business_products` DISABLE KEYS */;
INSERT INTO `business_products` VALUES (1,2,'Cơm Chiên Gà','food',35000.00,99,NULL,'/uploads/products/biz_2_1796818614605_to0oa.jpg',1,'2026-12-09 12:16:54','2026-12-09 12:16:59');
/*!40000 ALTER TABLE `business_products` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `businesses`
--

DROP TABLE IF EXISTS `businesses`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `businesses` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `owner_user_id` bigint unsigned NOT NULL,
  `business_name` varchar(180) NOT NULL,
  `tax_code` varchar(32) DEFAULT NULL,
  `phone` varchar(24) DEFAULT NULL,
  `status` enum('pending','active','disabled') NOT NULL DEFAULT 'pending',
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `tax_code` (`tax_code`),
  KEY `owner_user_id` (`owner_user_id`),
  CONSTRAINT `businesses_ibfk_1` FOREIGN KEY (`owner_user_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=3 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `businesses`
--

LOCK TABLES `businesses` WRITE;
/*!40000 ALTER TABLE `businesses` DISABLE KEYS */;
INSERT INTO `businesses` VALUES (1,2,'Công ty Mẫu ShipMatch','SM-TEST-001','0900000001','active','2026-10-26 01:25:11','2026-10-27 06:13:57'),(2,26,'Nâu food',NULL,'0869990493','active','2026-12-09 12:10:21','2026-12-09 12:19:27');
/*!40000 ALTER TABLE `businesses` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `coin_transactions`
--

DROP TABLE IF EXISTS `coin_transactions`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `coin_transactions` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `user_id` bigint unsigned NOT NULL,
  `type` enum('earn','redeem') COLLATE utf8mb4_unicode_ci NOT NULL,
  `coins` int NOT NULL,
  `balance_after` int NOT NULL,
  `description` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `reference_type` varchar(40) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `reference_id` bigint unsigned DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_coin_order_earn` (`user_id`,`type`,`reference_type`,`reference_id`),
  KEY `idx_coin_txns_user` (`user_id`,`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `coin_transactions`
--

LOCK TABLES `coin_transactions` WRITE;
/*!40000 ALTER TABLE `coin_transactions` DISABLE KEYS */;
/*!40000 ALTER TABLE `coin_transactions` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `delivery_quotes`
--

DROP TABLE IF EXISTS `delivery_quotes`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `delivery_quotes` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `quote_code` char(36) NOT NULL,
  `user_id` bigint unsigned NOT NULL,
  `service_id` bigint unsigned NOT NULL,
  `service_type` varchar(20) NOT NULL,
  `city` varchar(100) NOT NULL,
  `pickup_latitude` decimal(10,7) NOT NULL,
  `pickup_longitude` decimal(10,7) NOT NULL,
  `delivery_latitude` decimal(10,7) NOT NULL,
  `delivery_longitude` decimal(10,7) NOT NULL,
  `distance_km` decimal(10,3) NOT NULL,
  `chargeable_weight_kg` decimal(8,2) NOT NULL,
  `package_data` json NOT NULL,
  `breakdown` json NOT NULL,
  `quoted_amount` decimal(12,2) NOT NULL,
  `price_version` int unsigned NOT NULL,
  `discount_code` varchar(40) DEFAULT NULL,
  `expires_at` datetime NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `quote_code` (`quote_code`),
  KEY `idx_delivery_quotes_user_time` (`user_id`,`created_at`),
  KEY `fk_delivery_quote_service` (`service_id`),
  CONSTRAINT `fk_delivery_quote_service` FOREIGN KEY (`service_id`) REFERENCES `service_pricing` (`id`) ON DELETE RESTRICT,
  CONSTRAINT `fk_delivery_quote_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE RESTRICT
) ENGINE=InnoDB AUTO_INCREMENT=20 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `delivery_quotes`
--

LOCK TABLES `delivery_quotes` WRITE;
/*!40000 ALTER TABLE `delivery_quotes` DISABLE KEYS */;
INSERT INTO `delivery_quotes` VALUES (1,'22fa78e7-3872-46bc-aa50-233156415375',17,1,'standard','Bình Dương',10.8949000,106.7544000,10.8863000,106.7672000,1.693,1.00,'{\"widthCm\": 15, \"heightCm\": 10, \"lengthCm\": 20, \"weightKg\": 1, \"description\": \"Chuyến xe di chuyển\", \"chargeableWeightKg\": 1}','{\"total\": 33465, \"baseFee\": 25000, \"discount\": 0, \"weightFee\": 0, \"distanceFee\": 8465, \"bulkySurcharge\": 0, \"serviceSurcharge\": 0}',33465.00,1,NULL,'2026-11-27 22:58:21','2026-11-27 15:43:20'),(2,'20fd229f-49e0-4852-ab1c-9d4bf7bba9b7',17,1,'standard','Bình Dương',10.8949000,106.7544000,10.8863000,106.7672000,1.693,1.00,'{\"widthCm\": 15, \"heightCm\": 10, \"lengthCm\": 20, \"weightKg\": 1, \"description\": \"Chuyến xe di chuyển\", \"chargeableWeightKg\": 1}','{\"total\": 33465, \"baseFee\": 25000, \"discount\": 0, \"weightFee\": 0, \"distanceFee\": 8465, \"bulkySurcharge\": 0, \"serviceSurcharge\": 0}',33465.00,1,NULL,'2026-11-27 23:02:21','2026-11-27 15:47:20'),(3,'329ef07d-3759-4481-a268-06ce71c41979',17,1,'standard','Bình Dương',10.8949000,106.7544000,10.8863000,106.7672000,1.693,1.00,'{\"widthCm\": 15, \"heightCm\": 10, \"lengthCm\": 20, \"weightKg\": 1, \"description\": \"Chuyến xe di chuyển\", \"chargeableWeightKg\": 1}','{\"total\": 33465, \"baseFee\": 25000, \"discount\": 0, \"weightFee\": 0, \"distanceFee\": 8465, \"bulkySurcharge\": 0, \"serviceSurcharge\": 0}',33465.00,1,NULL,'2026-11-27 23:02:41','2026-11-27 15:47:41'),(4,'380fe0be-a235-48e2-aaf9-806cb9edf48d',17,1,'standard','Bình Dương',10.8949000,106.7544000,10.8863000,106.7672000,1.693,1.00,'{\"widthCm\": 15, \"heightCm\": 10, \"lengthCm\": 20, \"weightKg\": 1, \"description\": \"Chuyến xe di chuyển\", \"chargeableWeightKg\": 1}','{\"total\": 33465, \"baseFee\": 25000, \"discount\": 0, \"weightFee\": 0, \"distanceFee\": 8465, \"bulkySurcharge\": 0, \"serviceSurcharge\": 0}',33465.00,1,NULL,'2026-11-27 23:02:43','2026-11-27 15:47:42'),(5,'9da11994-0733-4ceb-bd03-767b3a577eae',17,1,'standard','Bình Dương',10.8949000,106.7544000,10.8863000,106.7672000,1.693,1.00,'{\"widthCm\": 15, \"heightCm\": 10, \"lengthCm\": 20, \"weightKg\": 1, \"description\": \"Chuyến xe di chuyển\", \"chargeableWeightKg\": 1}','{\"total\": 33465, \"baseFee\": 25000, \"discount\": 0, \"weightFee\": 0, \"distanceFee\": 8465, \"bulkySurcharge\": 0, \"serviceSurcharge\": 0}',33465.00,1,NULL,'2026-11-27 23:02:43','2026-11-27 15:47:42'),(6,'29e7d3c0-5588-45d3-8dde-924dbf67cfbd',17,1,'standard','Bình Dương',10.8949000,106.7544000,10.8863000,106.7672000,1.693,1.00,'{\"widthCm\": 15, \"heightCm\": 10, \"lengthCm\": 20, \"weightKg\": 1, \"description\": \"Chuyến xe di chuyển\", \"chargeableWeightKg\": 1}','{\"total\": 33465, \"baseFee\": 25000, \"discount\": 0, \"weightFee\": 0, \"distanceFee\": 8465, \"bulkySurcharge\": 0, \"serviceSurcharge\": 0}',33465.00,1,NULL,'2026-11-27 23:02:43','2026-11-27 15:47:43'),(7,'5ff116bc-fa84-44db-adb3-0a4f91a369a7',17,1,'standard','Bình Dương',10.8949000,106.7544000,10.8863000,106.7672000,1.693,1.00,'{\"widthCm\": 15, \"heightCm\": 10, \"lengthCm\": 20, \"weightKg\": 1, \"description\": \"Chuyến xe di chuyển\", \"chargeableWeightKg\": 1}','{\"total\": 33465, \"baseFee\": 25000, \"discount\": 0, \"weightFee\": 0, \"distanceFee\": 8465, \"bulkySurcharge\": 0, \"serviceSurcharge\": 0}',33465.00,1,NULL,'2026-11-27 23:02:44','2026-11-27 15:47:43'),(8,'cc498e4b-4e28-4335-ab6e-3eb38ed58a0e',17,1,'standard','Bình Dương',10.8949000,106.7544000,10.8863000,106.7672000,1.693,1.00,'{\"widthCm\": 15, \"heightCm\": 10, \"lengthCm\": 20, \"weightKg\": 1, \"description\": \"Tài Liệu\", \"chargeableWeightKg\": 1}','{\"total\": 33465, \"baseFee\": 25000, \"discount\": 0, \"weightFee\": 0, \"distanceFee\": 8465, \"bulkySurcharge\": 0, \"serviceSurcharge\": 0}',33465.00,1,NULL,'2026-11-27 23:05:40','2026-11-27 15:50:39'),(9,'85f39edf-dd7a-4258-9374-a08e636feb2d',17,1,'standard','Bình Dương',10.8949000,106.7544000,10.8863000,106.7672000,1.693,1.00,'{\"widthCm\": 15, \"heightCm\": 10, \"lengthCm\": 20, \"weightKg\": 1, \"description\": \"Tài Liệu\", \"chargeableWeightKg\": 1}','{\"total\": 33465, \"baseFee\": 25000, \"discount\": 0, \"weightFee\": 0, \"distanceFee\": 8465, \"bulkySurcharge\": 0, \"serviceSurcharge\": 0}',33465.00,1,NULL,'2026-11-27 23:20:20','2026-11-27 16:05:19'),(10,'8c85e35c-c878-481e-975a-c89de0702f02',17,1,'standard','Bình Dương',10.8949000,106.7544000,10.8863000,106.7672000,1.693,1.00,'{\"widthCm\": 15, \"heightCm\": 10, \"lengthCm\": 20, \"weightKg\": 1, \"description\": \"Tài Liệu\", \"chargeableWeightKg\": 1}','{\"total\": 33465, \"baseFee\": 25000, \"discount\": 0, \"weightFee\": 0, \"distanceFee\": 8465, \"bulkySurcharge\": 0, \"serviceSurcharge\": 0}',33465.00,1,NULL,'2026-11-27 23:33:03','2026-11-27 16:18:03'),(11,'a1aa3ae9-8ad5-48b8-8688-af1d42f182d6',17,1,'standard','Bình Dương',11.1528948,106.6245945,10.8863000,106.7672000,33.482,1.00,'{\"widthCm\": 15, \"heightCm\": 10, \"lengthCm\": 20, \"weightKg\": 1, \"description\": \"Tài Liệu\", \"chargeableWeightKg\": 1}','{\"total\": 192410, \"baseFee\": 25000, \"discount\": 0, \"weightFee\": 0, \"distanceFee\": 167410, \"bulkySurcharge\": 0, \"serviceSurcharge\": 0}',192410.00,1,NULL,'2026-11-28 00:08:42','2026-11-27 16:53:41'),(12,'8b147e50-00e5-4219-bb3a-f32582a42796',17,1,'standard','Bình Dương',11.1528186,106.6246746,10.8863000,106.7672000,33.470,1.00,'{\"widthCm\": 15, \"heightCm\": 10, \"lengthCm\": 20, \"weightKg\": 1, \"description\": \"Tài liệu\", \"chargeableWeightKg\": 1}','{\"total\": 192350, \"baseFee\": 25000, \"discount\": 0, \"weightFee\": 0, \"distanceFee\": 167350, \"bulkySurcharge\": 0, \"serviceSurcharge\": 0}',192350.00,1,NULL,'2026-11-28 00:19:02','2026-11-27 17:04:02'),(13,'4cb42902-eaa8-47e5-95e7-9378718e6292',17,1,'standard','Bình Dương',11.1528128,106.6246882,10.8863000,106.7672000,33.469,1.00,'{\"widthCm\": 15, \"heightCm\": 10, \"lengthCm\": 20, \"weightKg\": 1, \"description\": \"Đậu hủ\", \"chargeableWeightKg\": 1}','{\"total\": 192345, \"baseFee\": 25000, \"discount\": 0, \"weightFee\": 0, \"distanceFee\": 167345, \"bulkySurcharge\": 0, \"serviceSurcharge\": 0}',192345.00,1,NULL,'2026-11-28 00:21:47','2026-11-27 17:06:46'),(14,'411d296d-7d68-4455-938e-63001afceea9',18,1,'standard','Bình Dương',11.1528119,106.6247314,10.8863000,106.7672000,33.467,1.00,'{\"widthCm\": 15, \"heightCm\": 10, \"lengthCm\": 20, \"weightKg\": 1, \"description\": \"Tài Liệu\", \"chargeableWeightKg\": 1}','{\"total\": 192335, \"baseFee\": 25000, \"discount\": 0, \"weightFee\": 0, \"distanceFee\": 167335, \"bulkySurcharge\": 0, \"serviceSurcharge\": 0}',192335.00,1,NULL,'2026-11-28 00:24:04','2026-11-27 17:09:04'),(15,'53361fd6-1ad6-47a1-8fef-8153c2485b00',19,1,'standard','Bình Dương',11.1528016,106.6246752,10.8863000,106.7672000,33.468,1.00,'{\"widthCm\": 15, \"heightCm\": 10, \"lengthCm\": 20, \"weightKg\": 1, \"description\": \"Tài Liệu\", \"chargeableWeightKg\": 1}','{\"total\": 192340, \"baseFee\": 25000, \"discount\": 0, \"weightFee\": 0, \"distanceFee\": 167340, \"bulkySurcharge\": 0, \"serviceSurcharge\": 0}',192340.00,1,NULL,'2026-11-28 07:24:04','2026-11-28 00:09:03'),(16,'d7bffec6-4e0a-4ff9-8874-a7edb1c9ccf7',19,1,'standard','Bình Dương',11.1528182,106.6246835,10.8863000,106.7672000,33.470,1.00,'{\"widthCm\": 15, \"heightCm\": 10, \"lengthCm\": 20, \"weightKg\": 1, \"description\": \"Tài Liệu\", \"chargeableWeightKg\": 1}','{\"total\": 192350, \"baseFee\": 25000, \"discount\": 0, \"weightFee\": 0, \"distanceFee\": 167350, \"bulkySurcharge\": 0, \"serviceSurcharge\": 0}',192350.00,1,NULL,'2026-11-28 07:43:02','2026-11-28 00:28:02'),(17,'090915d1-2340-4ae5-b213-5abcc12a3081',19,1,'standard','Bình Dương',10.8949000,106.7544000,10.8863000,106.7672000,1.693,1.00,'{\"widthCm\": 15, \"heightCm\": 10, \"lengthCm\": 20, \"weightKg\": 1, \"description\": \"Tài Liệu\", \"chargeableWeightKg\": 1}','{\"total\": 33465, \"baseFee\": 25000, \"discount\": 0, \"weightFee\": 0, \"distanceFee\": 8465, \"bulkySurcharge\": 0, \"serviceSurcharge\": 0}',33465.00,1,NULL,'2026-11-28 07:44:37','2026-11-28 00:29:37'),(18,'5aad8c81-7fbd-4ad0-a286-be12bf4f2890',19,1,'standard','Bình Dương',11.1528234,106.6246708,10.8863000,106.7672000,33.471,1.00,'{\"widthCm\": 15, \"heightCm\": 10, \"lengthCm\": 20, \"weightKg\": 1, \"description\": \"Tài Liệu\", \"chargeableWeightKg\": 1}','{\"total\": 192355, \"baseFee\": 25000, \"discount\": 0, \"weightFee\": 0, \"distanceFee\": 167355, \"bulkySurcharge\": 0, \"serviceSurcharge\": 0}',192355.00,1,NULL,'2026-11-28 07:46:34','2026-11-28 00:31:34'),(19,'b5fba0cc-a115-4ee3-84d4-73171eb55a24',17,1,'standard','Bình Dương',11.1528182,106.6246835,10.8863000,106.7672000,33.470,1.00,'{\"widthCm\": 15, \"heightCm\": 10, \"lengthCm\": 20, \"weightKg\": 1, \"description\": \"Tài Liêu\", \"chargeableWeightKg\": 1}','{\"total\": 192350, \"baseFee\": 25000, \"discount\": 0, \"weightFee\": 0, \"distanceFee\": 167350, \"bulkySurcharge\": 0, \"serviceSurcharge\": 0}',192350.00,1,NULL,'2026-11-28 08:16:25','2026-11-28 01:01:25');
/*!40000 ALTER TABLE `delivery_quotes` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `discount_codes`
--

DROP TABLE IF EXISTS `discount_codes`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `discount_codes` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `code` varchar(40) NOT NULL,
  `discount_type` enum('fixed','percent') NOT NULL,
  `discount_value` decimal(12,2) NOT NULL,
  `max_discount` decimal(12,2) DEFAULT NULL,
  `min_order_amount` decimal(12,2) NOT NULL DEFAULT '0.00',
  `starts_at` datetime DEFAULT NULL,
  `expires_at` datetime DEFAULT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `code` (`code`)
) ENGINE=InnoDB AUTO_INCREMENT=2 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `discount_codes`
--

LOCK TABLES `discount_codes` WRITE;
/*!40000 ALTER TABLE `discount_codes` DISABLE KEYS */;
INSERT INTO `discount_codes` VALUES (1,'GIAM15','percent',15.00,NULL,0.00,NULL,NULL,1,'2026-12-09 08:58:03');
/*!40000 ALTER TABLE `discount_codes` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `driver_applications`
--

DROP TABLE IF EXISTS `driver_applications`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `driver_applications` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `user_id` bigint unsigned NOT NULL,
  `license_number` varchar(50) NOT NULL,
  `vehicle_type` enum('motorbike','car','van','truck','other') NOT NULL,
  `vehicle_plate` varchar(20) NOT NULL,
  `vehicle_brand` varchar(50) DEFAULT NULL,
  `vehicle_model` varchar(50) DEFAULT NULL,
  `status` enum('pending','approved','rejected') NOT NULL DEFAULT 'pending',
  `applicant_note` varchar(500) DEFAULT NULL,
  `review_note` varchar(500) DEFAULT NULL,
  `reviewed_by_user_id` bigint unsigned DEFAULT NULL,
  `reviewed_at` datetime DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_driver_applications_review` (`status`,`created_at`),
  KEY `fk_driver_application_user` (`user_id`),
  KEY `fk_driver_application_reviewer` (`reviewed_by_user_id`),
  CONSTRAINT `fk_driver_application_reviewer` FOREIGN KEY (`reviewed_by_user_id`) REFERENCES `users` (`id`) ON DELETE SET NULL,
  CONSTRAINT `fk_driver_application_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `driver_applications`
--

LOCK TABLES `driver_applications` WRITE;
/*!40000 ALTER TABLE `driver_applications` DISABLE KEYS */;
INSERT INTO `driver_applications` VALUES (1,16,'052204006979','motorbike','71K-119097',NULL,NULL,'approved',NULL,'',5,'2026-11-27 17:53:43','2026-11-27 10:47:48','2026-11-27 10:53:43'),(2,17,'06666','motorbike','51K-222222',NULL,NULL,'pending',NULL,NULL,NULL,NULL,'2026-11-28 01:00:15','2026-11-28 01:00:15'),(3,24,'0562556945','motorbike','61C246071',NULL,NULL,'approved',NULL,'',25,'2026-12-09 09:05:48','2026-12-09 02:01:32','2026-12-09 02:05:48');
/*!40000 ALTER TABLE `driver_applications` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `driver_assignment_history`
--

DROP TABLE IF EXISTS `driver_assignment_history`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `driver_assignment_history` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `order_id` bigint unsigned NOT NULL,
  `driver_user_id` bigint unsigned NOT NULL,
  `assignment_status` enum('proposed','accepted','rejected','completed','cancelled') NOT NULL,
  `assigned_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `accepted_at` datetime DEFAULT NULL,
  `rejected_at` datetime DEFAULT NULL,
  `rejection_reason` varchar(500) DEFAULT NULL,
  `completed_at` datetime DEFAULT NULL,
  `assignment_data` json DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_assignment_history_order` (`order_id`,`assignment_status`),
  CONSTRAINT `fk_assignment_history_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=16 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `driver_assignment_history`
--

LOCK TABLES `driver_assignment_history` WRITE;
/*!40000 ALTER TABLE `driver_assignment_history` DISABLE KEYS */;
INSERT INTO `driver_assignment_history` VALUES (1,6,4,'completed','2026-11-27 16:53:55','2026-11-27 23:54:05',NULL,NULL,'2026-11-28 06:54:09','{\"distanceKm\": 0, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-11-27 16:53:55'),(2,7,4,'rejected','2026-11-28 00:05:29',NULL,'2026-11-28 07:06:52','Không phù hợp với lộ trình',NULL,'{\"distanceKm\": 0, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-11-28 00:05:29'),(3,10,4,'completed','2026-11-28 00:09:09','2026-11-28 07:09:30',NULL,NULL,'2026-11-28 07:11:04','{\"distanceKm\": 0, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-11-28 00:09:09'),(4,8,4,'cancelled','2026-11-28 00:26:40','2026-11-28 07:28:29','2026-11-28 07:28:57','Không liên hệ được khách hàng',NULL,'{\"distanceKm\": 0, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-11-28 00:26:40'),(5,9,4,'cancelled','2026-11-28 00:29:58','2026-11-28 07:30:02','2026-11-28 07:30:39','Không liên hệ được khách hàng',NULL,'{\"distanceKm\": 0.01, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-11-28 00:29:58'),(6,13,4,'completed','2026-11-28 00:31:42','2026-11-28 07:31:53',NULL,NULL,'2026-11-28 07:50:34','{\"distanceKm\": 0, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-11-28 00:31:42'),(7,14,4,'completed','2026-11-28 01:01:37','2026-11-28 08:01:57',NULL,NULL,'2026-11-28 08:04:09','{\"distanceKm\": 0, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-11-28 01:01:37'),(8,16,24,'completed','2026-12-09 03:28:23','2026-12-09 10:28:27',NULL,NULL,'2026-12-09 13:32:36','{\"distanceKm\": 0, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-12-09 03:28:23'),(9,17,24,'completed','2026-12-09 08:26:21','2026-12-09 15:30:21',NULL,NULL,'2026-12-09 15:37:13','{\"distanceKm\": 0, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-12-09 08:26:21'),(10,18,24,'rejected','2026-12-09 15:32:32',NULL,'2026-12-09 22:32:41','Không phù hợp với lộ trình',NULL,'{\"distanceKm\": 0, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-12-09 15:32:32'),(11,22,24,'rejected','2026-12-09 15:38:37',NULL,'2026-12-09 22:41:32','Không phù hợp với lộ trình',NULL,'{\"distanceKm\": 1.55, \"etaMinutes\": 4, \"searchRadiusKm\": 5}','2026-12-09 15:38:37'),(12,21,24,'rejected','2026-12-09 15:41:32',NULL,'2026-12-09 22:41:39','Không phù hợp với lộ trình',NULL,'{\"distanceKm\": 1.55, \"etaMinutes\": 4, \"searchRadiusKm\": 5}','2026-12-09 15:41:32'),(13,20,24,'rejected','2026-12-09 15:41:39',NULL,'2026-12-09 22:41:40','Không phù hợp với lộ trình',NULL,'{\"distanceKm\": 1.55, \"etaMinutes\": 4, \"searchRadiusKm\": 5}','2026-12-09 15:41:39'),(14,19,24,'rejected','2026-12-09 15:41:40',NULL,'2026-12-09 22:41:42','Không phù hợp với lộ trình',NULL,'{\"distanceKm\": 1.55, \"etaMinutes\": 4, \"searchRadiusKm\": 5}','2026-12-09 15:41:40'),(15,22,24,'cancelled','2026-12-09 15:57:08','2026-12-09 22:57:08','2026-12-09 23:20:55','Khách bom đơn đồ ăn',NULL,NULL,'2026-12-09 15:57:08');
/*!40000 ALTER TABLE `driver_assignment_history` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `driver_assignments`
--

DROP TABLE IF EXISTS `driver_assignments`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `driver_assignments` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `order_id` bigint unsigned NOT NULL,
  `driver_user_id` bigint unsigned NOT NULL,
  `assigned_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `accepted_at` datetime DEFAULT NULL,
  `rejected_at` datetime DEFAULT NULL,
  `rejection_reason` varchar(500) DEFAULT NULL,
  `completed_at` datetime DEFAULT NULL,
  `is_current` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_assignments_order_current` (`order_id`,`is_current`),
  KEY `idx_assignments_driver_time` (`driver_user_id`,`assigned_at` DESC),
  CONSTRAINT `fk_assignment_driver` FOREIGN KEY (`driver_user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_assignment_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=16 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `driver_assignments`
--

LOCK TABLES `driver_assignments` WRITE;
/*!40000 ALTER TABLE `driver_assignments` DISABLE KEYS */;
INSERT INTO `driver_assignments` VALUES (1,6,4,'2026-11-27 16:53:55','2026-11-27 23:54:05',NULL,NULL,'2026-11-28 06:54:08',0,'2026-11-27 16:53:55'),(2,7,4,'2026-11-28 00:05:29',NULL,'2026-11-28 07:06:52','Không phù hợp với lộ trình',NULL,0,'2026-11-28 00:05:29'),(3,10,4,'2026-11-28 00:09:09','2026-11-28 07:09:29',NULL,NULL,'2026-11-28 07:11:04',0,'2026-11-28 00:09:09'),(4,8,4,'2026-11-28 00:26:40','2026-11-28 07:28:29','2026-11-28 07:28:57','Không liên hệ được khách hàng',NULL,0,'2026-11-28 00:26:40'),(5,9,4,'2026-11-28 00:29:58','2026-11-28 07:30:02','2026-11-28 07:30:39','Không liên hệ được khách hàng',NULL,0,'2026-11-28 00:29:58'),(6,13,4,'2026-11-28 00:31:41','2026-11-28 07:31:53',NULL,NULL,'2026-11-28 07:50:34',0,'2026-11-28 00:31:41'),(7,14,4,'2026-11-28 01:01:37','2026-11-28 08:01:57',NULL,NULL,'2026-11-28 08:04:09',0,'2026-11-28 01:01:37'),(8,16,24,'2026-12-09 03:28:23','2026-12-09 10:28:27',NULL,NULL,'2026-12-09 13:32:36',0,'2026-12-09 03:28:23'),(9,17,24,'2026-12-09 08:26:21','2026-12-09 15:30:21',NULL,NULL,'2026-12-09 15:37:13',0,'2026-12-09 08:26:21'),(10,18,24,'2026-12-09 15:32:32',NULL,'2026-12-09 22:32:41','Không phù hợp với lộ trình',NULL,0,'2026-12-09 15:32:32'),(11,22,24,'2026-12-09 15:38:37',NULL,'2026-12-09 22:41:32','Không phù hợp với lộ trình','2026-12-09 23:20:55',0,'2026-12-09 15:38:37'),(12,21,24,'2026-12-09 15:41:32',NULL,'2026-12-09 22:41:39','Không phù hợp với lộ trình',NULL,0,'2026-12-09 15:41:32'),(13,20,24,'2026-12-09 15:41:39',NULL,'2026-12-09 22:41:40','Không phù hợp với lộ trình',NULL,0,'2026-12-09 15:41:39'),(14,19,24,'2026-12-09 15:41:40',NULL,'2026-12-09 22:41:42','Không phù hợp với lộ trình',NULL,0,'2026-12-09 15:41:40'),(15,22,24,'2026-12-09 15:57:08','2026-12-09 22:57:08',NULL,NULL,'2026-12-09 23:20:55',0,'2026-12-09 15:57:08');
/*!40000 ALTER TABLE `driver_assignments` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `driver_bank_accounts`
--

DROP TABLE IF EXISTS `driver_bank_accounts`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `driver_bank_accounts` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `user_id` bigint unsigned NOT NULL,
  `bank_name` varchar(100) NOT NULL,
  `account_number` varchar(50) NOT NULL,
  `account_holder` varchar(120) NOT NULL,
  `is_default` tinyint(1) NOT NULL DEFAULT '0',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_driver_bank_user` (`user_id`),
  CONSTRAINT `fk_driver_bank_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=3 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `driver_bank_accounts`
--

LOCK TABLES `driver_bank_accounts` WRITE;
/*!40000 ALTER TABLE `driver_bank_accounts` DISABLE KEYS */;
INSERT INTO `driver_bank_accounts` VALUES (1,23,'MB Bank','123456789','DO KHAC MANH',1,'2026-12-09 07:51:26'),(2,24,'MB Bank','6505157714','PHAM HUU TIEN',1,'2026-12-09 17:30:13');
/*!40000 ALTER TABLE `driver_bank_accounts` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `driver_locations`
--

DROP TABLE IF EXISTS `driver_locations`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `driver_locations` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `user_id` bigint unsigned NOT NULL,
  `latitude` decimal(10,7) NOT NULL,
  `longitude` decimal(10,7) NOT NULL,
  `accuracy_meters` int unsigned DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_driver_locations_user_time` (`user_id`,`created_at` DESC),
  CONSTRAINT `fk_driver_location_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=98 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `driver_locations`
--

LOCK TABLES `driver_locations` WRITE;
/*!40000 ALTER TABLE `driver_locations` DISABLE KEYS */;
INSERT INTO `driver_locations` VALUES (1,4,11.1528948,106.6245945,155,'2026-11-27 16:37:00'),(2,4,11.1528948,106.6245945,155,'2026-11-27 16:53:54'),(3,4,11.1528128,106.6246882,172,'2026-11-27 17:04:24'),(4,4,11.1528128,106.6246882,172,'2026-11-27 17:04:38'),(5,4,11.1528128,106.6246882,172,'2026-11-27 17:06:07'),(6,4,11.1527921,106.6246751,179,'2026-11-28 00:05:29'),(7,4,11.1528182,106.6246835,179,'2026-11-28 00:26:38'),(8,4,11.1528182,106.6246835,179,'2026-11-28 00:29:58'),(9,4,11.1528234,106.6246708,179,'2026-11-28 00:31:08'),(10,4,11.1528182,106.6246835,179,'2026-11-28 01:01:32'),(11,24,9.9953990,106.5970761,149,'2026-12-09 02:42:17'),(12,24,9.9953990,106.5970761,149,'2026-12-09 02:52:59'),(13,24,9.9953990,106.5970761,149,'2026-12-09 02:56:46'),(14,24,9.9953989,106.5970760,212,'2026-12-09 03:28:23'),(15,24,9.9953990,106.5970761,149,'2026-12-09 04:34:14'),(16,24,9.9953989,106.5970760,212,'2026-12-09 05:02:30'),(17,24,9.9953989,106.5970760,212,'2026-12-09 05:33:08'),(18,24,9.9953990,106.5970761,149,'2026-12-09 05:52:22'),(19,24,9.9953990,106.5970761,149,'2026-12-09 06:04:48'),(20,24,9.9953990,106.5970761,149,'2026-12-09 06:14:51'),(21,24,9.9953989,106.5970760,212,'2026-12-09 06:19:53'),(22,24,9.9953989,106.5970760,212,'2026-12-09 06:29:55'),(23,24,9.9953989,106.5970760,212,'2026-12-09 06:45:01'),(24,24,9.9953990,106.5970761,149,'2026-12-09 08:26:21'),(25,24,9.9953990,106.5970761,149,'2026-12-09 08:28:34'),(26,24,9.9953990,106.5970761,5,'2026-12-09 08:30:54'),(27,24,9.9953990,106.5970761,5,'2026-12-09 08:30:56'),(28,24,9.9953990,106.5970761,5,'2026-12-09 08:30:58'),(29,24,9.9953990,106.5970760,5,'2026-12-09 08:31:00'),(30,24,9.9953990,106.5970760,5,'2026-12-09 08:31:02'),(31,24,9.9953990,106.5970760,5,'2026-12-09 08:31:04'),(32,24,9.9953990,106.5970760,5,'2026-12-09 08:31:06'),(33,24,9.9953990,106.5970760,5,'2026-12-09 08:31:08'),(34,24,9.9953990,106.5970760,5,'2026-12-09 08:31:10'),(35,24,9.9875307,106.5928933,5,'2026-12-09 08:35:56'),(36,24,9.9871967,106.5944852,5,'2026-12-09 08:35:58'),(37,24,9.9883513,106.5959085,5,'2026-12-09 08:36:00'),(38,24,9.9892113,106.5974813,5,'2026-12-09 08:36:02'),(39,24,9.9905172,106.5974676,5,'2026-12-09 08:36:04'),(40,24,9.9917743,106.5962141,5,'2026-12-09 08:36:06'),(41,24,9.9933808,106.5955720,5,'2026-12-09 08:36:07'),(42,24,9.9942386,106.5962862,5,'2026-12-09 08:36:09'),(43,24,9.9954440,106.5969430,5,'2026-12-09 08:36:11'),(44,24,9.9962417,106.5971966,5,'2026-12-09 08:36:54'),(45,24,9.9982281,106.6068969,5,'2026-12-09 08:36:56'),(46,24,10.0088546,106.6134936,5,'2026-12-09 08:36:58'),(47,24,10.0201703,106.6132866,5,'2026-12-09 08:37:00'),(48,24,10.0307074,106.6063770,5,'2026-12-09 08:37:02'),(49,24,10.0404964,106.5988163,5,'2026-12-09 08:37:04'),(50,24,10.0487585,106.6023624,5,'2026-12-09 08:37:06'),(51,24,10.0575129,106.6087207,5,'2026-12-09 08:37:08'),(52,24,10.0666696,106.6098228,5,'2026-12-09 08:37:10'),(53,24,10.0735690,106.6021270,5,'2026-12-09 08:37:11'),(54,24,9.9953989,106.5970760,212,'2026-12-09 15:32:27'),(55,24,9.9953989,106.5970760,212,'2026-12-09 15:32:32'),(56,24,9.9953989,106.5970760,212,'2026-12-09 15:41:19'),(57,24,9.9953990,106.5970761,149,'2026-12-09 15:41:53'),(58,24,10.0013229,106.5927379,5,'2026-12-09 15:57:19'),(59,24,10.0050345,106.5907557,5,'2026-12-09 15:57:21'),(60,24,10.0092672,106.5905994,5,'2026-12-09 15:57:23'),(61,24,10.0133298,106.5895666,5,'2026-12-09 15:57:25'),(62,24,10.0170061,106.5891407,5,'2026-12-09 15:57:30'),(63,24,10.0201367,106.5921640,5,'2026-12-09 15:57:32'),(64,24,10.0198859,106.5950808,5,'2026-12-09 15:57:34'),(65,24,10.0184790,106.5992455,5,'2026-12-09 15:57:36'),(66,24,10.0149980,106.5977720,5,'2026-12-09 15:57:38'),(67,24,10.0013229,106.5927379,5,'2026-12-09 16:09:08'),(68,24,10.0050345,106.5907557,5,'2026-12-09 16:09:10'),(69,24,10.0092672,106.5905994,5,'2026-12-09 16:09:12'),(70,24,10.0133298,106.5895666,5,'2026-12-09 16:09:14'),(71,24,10.0170061,106.5891407,5,'2026-12-09 16:09:16'),(72,24,10.0201367,106.5921640,5,'2026-12-09 16:09:18'),(73,24,10.0198859,106.5950808,5,'2026-12-09 16:09:20'),(74,24,10.0184790,106.5992455,5,'2026-12-09 16:09:22'),(75,24,10.0149980,106.5977720,5,'2026-12-09 16:09:24'),(76,24,9.9978500,106.5931250,5,'2026-12-09 16:14:16'),(77,24,9.9992000,106.5942500,5,'2026-12-09 16:14:18'),(78,24,10.0005500,106.5953750,5,'2026-12-09 16:14:20'),(79,24,10.0019000,106.5965000,5,'2026-12-09 16:14:22'),(80,24,10.0182895,106.5904673,5,'2026-12-09 16:14:26'),(81,24,10.0202858,106.5941726,5,'2026-12-09 16:14:30'),(82,24,10.0179820,106.5991960,5,'2026-12-09 16:14:33'),(83,24,10.0128779,106.5991515,5,'2026-12-09 16:14:35'),(84,24,10.0085000,106.6020000,5,'2026-12-09 16:14:36'),(85,24,9.9951293,106.5968353,5,'2026-12-09 16:19:38'),(86,24,9.9968934,106.5943659,5,'2026-12-09 16:19:41'),(87,24,10.0015498,106.5926347,5,'2026-12-09 16:19:43'),(88,24,10.0058558,106.5906277,5,'2026-12-09 16:19:45'),(89,24,10.0107902,106.5906925,5,'2026-12-09 16:19:47'),(90,24,10.0152850,106.5886017,5,'2026-12-09 16:19:49'),(91,24,10.0189751,106.5911673,5,'2026-12-09 16:19:51'),(92,24,10.0202212,106.5942547,5,'2026-12-09 16:19:53'),(93,24,10.0185390,106.5990110,5,'2026-12-09 16:19:55'),(94,24,9.9953990,106.5970761,5,'2026-12-09 16:20:32'),(95,24,9.9953990,106.5970761,5,'2026-12-09 16:20:34'),(96,24,9.9953990,106.5970761,5,'2026-12-09 16:20:36'),(97,24,9.9953990,106.5970761,5,'2026-12-09 16:20:38');
/*!40000 ALTER TABLE `driver_locations` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `driver_profiles`
--

DROP TABLE IF EXISTS `driver_profiles`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `driver_profiles` (
  `user_id` bigint unsigned NOT NULL,
  `vehicle_type` enum('motorbike','car','van','truck','other') NOT NULL DEFAULT 'motorbike',
  `vehicle_plate` varchar(20) DEFAULT NULL,
  `is_available` tinyint(1) NOT NULL DEFAULT '0',
  `current_latitude` decimal(10,7) DEFAULT NULL,
  `current_longitude` decimal(10,7) DEFAULT NULL,
  `rating` decimal(3,2) NOT NULL DEFAULT '5.00',
  `completed_orders` int unsigned NOT NULL DEFAULT '0',
  `approval_status` enum('pending','approved','rejected') NOT NULL DEFAULT 'pending',
  `review_note` varchar(500) DEFAULT NULL,
  `reviewed_by_user_id` bigint unsigned DEFAULT NULL,
  `reviewed_at` datetime DEFAULT NULL,
  `last_location_at` datetime DEFAULT NULL,
  PRIMARY KEY (`user_id`),
  CONSTRAINT `driver_profiles_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `driver_profiles`
--

LOCK TABLES `driver_profiles` WRITE;
/*!40000 ALTER TABLE `driver_profiles` DISABLE KEYS */;
INSERT INTO `driver_profiles` VALUES (4,'motorbike','59X1-TEST',1,11.1528182,106.6246835,4.80,28,'approved',NULL,NULL,NULL,'2026-11-28 08:01:32'),(16,'motorbike','71K-119097',0,NULL,NULL,5.00,0,'approved',NULL,5,'2026-11-27 17:53:43',NULL),(24,'motorbike','61C246071',1,9.9953990,106.5970761,4.50,2,'approved',NULL,25,'2026-12-09 09:05:48','2026-12-09 23:20:38');
/*!40000 ALTER TABLE `driver_profiles` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `food_bomb_reports`
--

DROP TABLE IF EXISTS `food_bomb_reports`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `food_bomb_reports` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `order_id` bigint unsigned NOT NULL,
  `driver_user_id` bigint unsigned NOT NULL,
  `shop_payout_amount` decimal(12,2) NOT NULL DEFAULT '0.00',
  `compensated` tinyint(1) NOT NULL DEFAULT '0',
  `proof_image` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `note` varchar(300) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_food_bomb_order` (`order_id`),
  KEY `idx_food_bomb_driver_date` (`driver_user_id`,`created_at`)
) ENGINE=InnoDB AUTO_INCREMENT=2 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `food_bomb_reports`
--

LOCK TABLES `food_bomb_reports` WRITE;
/*!40000 ALTER TABLE `food_bomb_reports` DISABLE KEYS */;
INSERT INTO `food_bomb_reports` VALUES (1,22,24,33250.00,1,'/api/uploads/proofs/order-22-bomb-1796833255293-26c289fb.png',NULL,'2026-12-09 16:20:55');
/*!40000 ALTER TABLE `food_bomb_reports` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `google_auth`
--

DROP TABLE IF EXISTS `google_auth`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `google_auth` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `user_id` bigint unsigned NOT NULL,
  `google_id` varchar(100) NOT NULL,
  `email` varchar(254) NOT NULL,
  `name` varchar(255) DEFAULT NULL,
  `picture` varchar(500) DEFAULT NULL,
  `access_token` text,
  `refresh_token` text,
  `token_expires_at` datetime DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `user_id` (`user_id`),
  UNIQUE KEY `google_id` (`google_id`),
  KEY `idx_google_auth_google_id` (`google_id`),
  CONSTRAINT `fk_google_auth_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `google_auth`
--

LOCK TABLES `google_auth` WRITE;
/*!40000 ALTER TABLE `google_auth` DISABLE KEYS */;
/*!40000 ALTER TABLE `google_auth` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `order_items`
--

DROP TABLE IF EXISTS `order_items`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `order_items` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `order_id` bigint unsigned NOT NULL,
  `description` varchar(255) NOT NULL,
  `quantity` int NOT NULL DEFAULT '1',
  `unit_weight_kg` decimal(8,2) DEFAULT NULL,
  `unit_value` decimal(12,2) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_order_items_order` (`order_id`),
  CONSTRAINT `fk_order_item_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=22 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `order_items`
--

LOCK TABLES `order_items` WRITE;
/*!40000 ALTER TABLE `order_items` DISABLE KEYS */;
INSERT INTO `order_items` VALUES (1,2,'Chuyến xe di chuyển',1,1.00,NULL,'2026-11-27 15:47:44'),(2,3,'Tài Liệu',1,1.00,NULL,'2026-11-27 15:50:43'),(3,4,'Tài Liệu',1,1.00,NULL,'2026-11-27 16:05:21'),(4,5,'Tài Liệu',1,1.00,NULL,'2026-11-27 16:18:06'),(5,6,'Tài Liệu',1,1.00,NULL,'2026-11-27 16:53:46'),(6,7,'Tài liệu',1,1.00,NULL,'2026-11-27 17:04:09'),(7,8,'Đậu hủ',1,1.00,NULL,'2026-11-27 17:07:04'),(8,9,'Tài Liệu',1,1.00,NULL,'2026-11-27 17:09:10'),(9,10,'Tài Liệu',1,1.00,NULL,'2026-11-28 00:09:09'),(10,11,'Tài Liệu',1,1.00,NULL,'2026-11-28 00:28:06'),(11,12,'Tài Liệu',1,1.00,NULL,'2026-11-28 00:29:48'),(12,13,'Tài Liệu',1,1.00,NULL,'2026-11-28 00:31:40'),(13,14,'Tài Liêu',1,1.00,NULL,'2026-11-28 01:01:37'),(14,15,'Quan',1,1.00,NULL,'2026-12-08 17:06:36'),(15,16,'Quan',1,1.00,NULL,'2026-12-09 03:26:50'),(16,17,'[Đặt xe · Xe máy] Chuyến đi hành khách',1,1.00,NULL,'2026-12-09 08:25:26'),(17,18,'[Đặt xe · Xe máy] Chuyến đi hành khách',1,1.00,NULL,'2026-12-09 09:15:36'),(18,19,'[Đặt đồ ăn · Nâu food] 1x Cơm Chiên Gà (Tiền món: 35.000 đ)',1,1.00,NULL,'2026-12-09 15:15:25'),(19,20,'[Đặt đồ ăn · Nâu food] 1x Cơm Chiên Gà (Tiền món: 35.000 đ)',1,1.00,NULL,'2026-12-09 15:15:47'),(20,21,'[Đặt đồ ăn · Nâu food] 1x Cơm Chiên Gà (Tiền món: 35.000 đ)',1,1.00,NULL,'2026-12-09 15:16:18'),(21,22,'[Đặt đồ ăn · Nâu food] 1x Cơm Chiên Gà (Tiền món: 35.000 đ)',1,1.00,NULL,'2026-12-09 15:31:41');
/*!40000 ALTER TABLE `order_items` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `order_status_transitions`
--

DROP TABLE IF EXISTS `order_status_transitions`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `order_status_transitions` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `order_id` bigint unsigned NOT NULL,
  `from_status` varchar(50) DEFAULT NULL,
  `to_status` varchar(50) NOT NULL,
  `changed_by` int unsigned NOT NULL,
  `changed_by_role` varchar(50) DEFAULT NULL,
  `reason` varchar(500) DEFAULT NULL,
  `notes` varchar(1000) DEFAULT NULL,
  `data` json DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_order_transitions_order` (`order_id`,`created_at`),
  CONSTRAINT `fk_transition_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=87 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `order_status_transitions`
--

LOCK TABLES `order_status_transitions` WRITE;
/*!40000 ALTER TABLE `order_status_transitions` DISABLE KEYS */;
INSERT INTO `order_status_transitions` VALUES (1,2,NULL,'pending_assignment',17,'customer','Đơn hàng được tạo',NULL,NULL,'2026-11-27 15:47:44'),(2,3,NULL,'pending_assignment',17,'customer','Đơn hàng được tạo',NULL,NULL,'2026-11-27 15:50:43'),(3,4,NULL,'pending_assignment',17,'customer','Đơn hàng được tạo',NULL,NULL,'2026-11-27 16:05:21'),(4,5,NULL,'pending_assignment',17,'customer','Đơn hàng được tạo',NULL,NULL,'2026-11-27 16:18:06'),(5,6,NULL,'pending_assignment',17,'customer','Đơn hàng được tạo',NULL,NULL,'2026-11-27 16:53:46'),(6,6,'searching_driver','driver_proposed',4,'system','Đã tìm thấy tài xế gần nhất',NULL,'{\"distanceKm\": 0, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-11-27 16:53:55'),(7,6,'driver_proposed','driver_accepted',4,'driver','Tài xế đã nhận đơn',NULL,NULL,'2026-11-27 16:54:05'),(8,7,NULL,'pending_assignment',17,'customer','Đơn hàng được tạo',NULL,NULL,'2026-11-27 17:04:09'),(9,8,NULL,'pending_assignment',17,'customer','Đơn hàng được tạo',NULL,NULL,'2026-11-27 17:07:07'),(10,9,NULL,'pending_assignment',18,'customer','Đơn hàng được tạo',NULL,NULL,'2026-11-27 17:09:10'),(11,6,'driver_accepted','pickup_in_progress',4,'driver','Tài xế đã đến điểm lấy',NULL,NULL,'2026-11-27 23:54:03'),(12,6,'pickup_in_progress','picked_up',4,'driver','Tài xế đã nhận hàng',NULL,NULL,'2026-11-27 23:54:06'),(13,6,'picked_up','delivery_in_progress',4,'driver','Bắt đầu giao hàng',NULL,NULL,'2026-11-27 23:54:06'),(14,6,'delivery_in_progress','delivered',4,'driver','Giao hàng thành công',NULL,NULL,'2026-11-27 23:54:07'),(15,7,'searching_driver','driver_proposed',4,'system','Đã tìm thấy tài xế gần nhất',NULL,'{\"distanceKm\": 0, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-11-28 00:05:29'),(16,7,'driver_proposed','searching_driver',4,'driver','Không phù hợp với lộ trình',NULL,NULL,'2026-11-28 00:06:52'),(17,10,NULL,'pending_assignment',19,'customer','Đơn hàng được tạo',NULL,NULL,'2026-11-28 00:09:09'),(18,10,'searching_driver','driver_proposed',4,'system','Đã tìm thấy tài xế gần nhất',NULL,'{\"distanceKm\": 0, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-11-28 00:09:10'),(19,10,'driver_proposed','driver_accepted',4,'driver','Tài xế đã nhận đơn',NULL,NULL,'2026-11-28 00:09:30'),(20,10,'driver_accepted','pickup_in_progress',4,'driver','Tài xế đã đến điểm lấy',NULL,NULL,'2026-11-28 00:09:52'),(21,10,'pickup_in_progress','picked_up',4,'driver','Tài xế đã nhận hàng',NULL,NULL,'2026-11-28 00:10:04'),(22,10,'picked_up','delivery_in_progress',4,'driver','Bắt đầu giao hàng',NULL,NULL,'2026-11-28 00:10:41'),(23,10,'delivery_in_progress','delivered',4,'driver','Giao hàng thành công',NULL,NULL,'2026-11-28 00:11:04'),(24,8,'searching_driver','driver_proposed',4,'system','Đã tìm thấy tài xế gần nhất',NULL,'{\"distanceKm\": 0, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-11-28 00:26:42'),(25,11,NULL,'pending_assignment',19,'customer','Đơn hàng được tạo',NULL,NULL,'2026-11-28 00:28:06'),(26,8,'driver_proposed','driver_accepted',4,'driver','Tài xế đã nhận đơn',NULL,NULL,'2026-11-28 00:28:29'),(27,11,'searching_driver','cancelled',19,'customer','Thời gian chờ quá lâu',NULL,NULL,'2026-11-28 00:28:51'),(28,8,'driver_accepted','searching_driver',4,'driver','Không liên hệ được khách hàng',NULL,NULL,'2026-11-28 00:28:57'),(29,12,NULL,'pending_assignment',19,'customer','Đơn hàng được tạo',NULL,NULL,'2026-11-28 00:29:48'),(30,9,'searching_driver','driver_proposed',4,'system','Đã tìm thấy tài xế gần nhất',NULL,'{\"distanceKm\": 0.01, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-11-28 00:29:58'),(31,9,'driver_proposed','driver_accepted',4,'driver','Tài xế đã nhận đơn',NULL,NULL,'2026-11-28 00:30:02'),(32,9,'driver_accepted','searching_driver',4,'driver','Không liên hệ được khách hàng',NULL,NULL,'2026-11-28 00:30:39'),(33,12,'searching_driver','cancelled',19,'customer','Nhập sai địa chỉ lấy hoặc giao',NULL,NULL,'2026-11-28 00:30:50'),(34,13,NULL,'pending_assignment',19,'customer','Đơn hàng được tạo',NULL,NULL,'2026-11-28 00:31:40'),(35,13,'searching_driver','driver_proposed',4,'system','Đã tìm thấy tài xế gần nhất',NULL,'{\"distanceKm\": 0, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-11-28 00:31:43'),(36,13,'driver_proposed','driver_accepted',4,'driver','Tài xế đã nhận đơn',NULL,NULL,'2026-11-28 00:31:53'),(37,13,'driver_accepted','pickup_in_progress',4,'driver','Tài xế đã đến điểm lấy',NULL,NULL,'2026-11-28 00:32:16'),(38,13,'pickup_in_progress','picked_up',4,'driver','Tài xế đã nhận hàng',NULL,NULL,'2026-11-28 00:50:32'),(39,13,'picked_up','delivery_in_progress',4,'driver','Bắt đầu giao hàng',NULL,NULL,'2026-11-28 00:50:33'),(40,13,'delivery_in_progress','delivered',4,'driver','Giao hàng thành công',NULL,NULL,'2026-11-28 00:50:34'),(41,14,NULL,'pending_assignment',17,'customer','Đơn hàng được tạo',NULL,NULL,'2026-11-28 01:01:37'),(42,14,'searching_driver','driver_proposed',4,'system','Đã tìm thấy tài xế gần nhất',NULL,'{\"distanceKm\": 0, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-11-28 01:01:37'),(43,14,'driver_proposed','driver_accepted',4,'driver','Tài xế đã nhận đơn',NULL,NULL,'2026-11-28 01:01:57'),(44,14,'driver_accepted','pickup_in_progress',4,'driver','Tài xế đã đến điểm lấy',NULL,NULL,'2026-11-28 01:02:30'),(45,14,'pickup_in_progress','picked_up',4,'driver','Tài xế đã nhận hàng',NULL,NULL,'2026-11-28 01:02:42'),(46,14,'picked_up','delivery_in_progress',4,'driver','Bắt đầu giao hàng',NULL,NULL,'2026-11-28 01:03:01'),(47,14,'delivery_in_progress','delivered',4,'driver','Giao hàng thành công',NULL,NULL,'2026-11-28 01:04:09'),(48,15,NULL,'pending_assignment',23,'customer','Đơn hàng được tạo',NULL,NULL,'2026-12-08 17:06:36'),(49,16,NULL,'pending_assignment',23,'customer','Đơn hàng được tạo',NULL,NULL,'2026-12-09 03:26:50'),(50,16,'searching_driver','driver_proposed',24,'system','Đã tìm thấy tài xế gần nhất',NULL,'{\"distanceKm\": 0, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-12-09 03:28:23'),(51,16,'driver_proposed','driver_accepted',24,'driver','Tài xế đã nhận đơn',NULL,NULL,'2026-12-09 03:28:27'),(52,16,'driver_accepted','pickup_in_progress',24,'driver','Tài xế đã đến điểm lấy',NULL,NULL,'2026-12-09 05:52:35'),(53,16,'pickup_in_progress','picked_up',24,'driver','Tài xế đã chụp minh chứng và nhận hàng',NULL,NULL,'2026-12-09 05:52:53'),(54,16,'picked_up','delivery_in_progress',24,'driver','Bắt đầu giao hàng',NULL,NULL,'2026-12-09 05:53:03'),(55,16,'delivery_in_progress','delivered',24,'driver','Đã chụp minh chứng và giao hàng thành công',NULL,NULL,'2026-12-09 06:32:36'),(56,15,'pending_assignment','cancelled',23,'customer','Không còn nhu cầu giao hàng',NULL,NULL,'2026-12-09 07:47:45'),(57,17,NULL,'pending_assignment',23,'customer','Đơn hàng được tạo',NULL,NULL,'2026-12-09 08:25:26'),(58,17,'searching_driver','driver_proposed',24,'system','Đã tìm thấy tài xế gần nhất',NULL,'{\"distanceKm\": 0, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-12-09 08:26:21'),(59,17,'driver_proposed','driver_accepted',24,'driver','Tài xế đã nhận đơn',NULL,NULL,'2026-12-09 08:30:21'),(60,17,'driver_accepted','pickup_in_progress',24,'driver','Tài xế đã đến điểm đón',NULL,NULL,'2026-12-09 08:30:55'),(61,17,'pickup_in_progress','picked_up',24,'driver','Tài xế đã đón khách',NULL,NULL,'2026-12-09 08:36:13'),(62,17,'picked_up','delivery_in_progress',24,'driver','Đang chở khách đến điểm đến',NULL,NULL,'2026-12-09 08:36:25'),(63,17,'delivery_in_progress','delivered',24,'driver','Hoàn tất chuyến xe',NULL,NULL,'2026-12-09 08:37:13'),(64,18,NULL,'pending_assignment',23,'customer','Đặt chuyến xe thành công',NULL,NULL,'2026-12-09 09:15:36'),(65,19,NULL,'pending_assignment',23,'customer','Đơn hàng được tạo',NULL,NULL,'2026-12-09 15:15:25'),(66,20,NULL,'pending_assignment',23,'customer','Đơn hàng được tạo',NULL,NULL,'2026-12-09 15:15:47'),(67,21,NULL,'pending_assignment',23,'customer','Đơn hàng được tạo',NULL,NULL,'2026-12-09 15:16:18'),(68,22,NULL,'pending_assignment',23,'customer','Đơn hàng được tạo',NULL,NULL,'2026-12-09 15:31:41'),(69,18,'searching_driver','driver_proposed',24,'system','Đã tìm thấy tài xế gần nhất',NULL,'{\"distanceKm\": 0, \"etaMinutes\": 2, \"searchRadiusKm\": 5}','2026-12-09 15:32:32'),(70,18,'driver_proposed','searching_driver',24,'driver','Không phù hợp với lộ trình',NULL,NULL,'2026-12-09 15:32:41'),(71,22,'searching_driver','driver_proposed',24,'system','Đã tìm thấy tài xế gần nhất',NULL,'{\"distanceKm\": 1.55, \"etaMinutes\": 4, \"searchRadiusKm\": 5}','2026-12-09 15:38:37'),(72,22,'driver_proposed','searching_driver',24,'driver','Không phù hợp với lộ trình',NULL,NULL,'2026-12-09 15:41:32'),(73,21,'searching_driver','driver_proposed',24,'system','Đã tìm thấy tài xế gần nhất',NULL,'{\"distanceKm\": 1.55, \"etaMinutes\": 4, \"searchRadiusKm\": 5}','2026-12-09 15:41:32'),(74,21,'driver_proposed','searching_driver',24,'driver','Không phù hợp với lộ trình',NULL,NULL,'2026-12-09 15:41:39'),(75,20,'searching_driver','driver_proposed',24,'system','Đã tìm thấy tài xế gần nhất',NULL,'{\"distanceKm\": 1.55, \"etaMinutes\": 4, \"searchRadiusKm\": 5}','2026-12-09 15:41:39'),(76,20,'driver_proposed','searching_driver',24,'driver','Không phù hợp với lộ trình',NULL,NULL,'2026-12-09 15:41:40'),(77,19,'searching_driver','driver_proposed',24,'system','Đã tìm thấy tài xế gần nhất',NULL,'{\"distanceKm\": 1.55, \"etaMinutes\": 4, \"searchRadiusKm\": 5}','2026-12-09 15:41:40'),(78,19,'driver_proposed','searching_driver',24,'driver','Không phù hợp với lộ trình',NULL,NULL,'2026-12-09 15:41:42'),(79,21,'searching_driver','cancelled',23,'customer','Lý do khác',NULL,NULL,'2026-12-09 15:44:21'),(80,20,'searching_driver','cancelled',23,'customer','Không liên hệ được người nhận',NULL,NULL,'2026-12-09 15:47:25'),(81,19,'searching_driver','cancelled',23,'customer','Muốn thay đổi loại dịch vụ',NULL,NULL,'2026-12-09 15:47:30'),(82,22,'searching_driver','driver_accepted',24,'driver','Tài xế đã nhận đơn',NULL,NULL,'2026-12-09 15:57:08'),(83,22,'driver_accepted','pickup_in_progress',24,'driver','Shipper đã đến quán lấy món',NULL,NULL,'2026-12-09 16:19:57'),(84,22,'pickup_in_progress','picked_up',24,'driver','Shipper đã chụp minh chứng và lấy món tại quán',NULL,NULL,'2026-12-09 16:20:14'),(85,22,'picked_up','delivery_in_progress',24,'driver','Shipper đang giao món cho khách',NULL,NULL,'2026-12-09 16:20:25'),(86,22,'delivery_in_progress','delivery_failed',24,'driver','Khách bom đơn (đã chụp nhật ký 3 cuộc gọi trong 10 phút)',NULL,NULL,'2026-12-09 16:20:55');
/*!40000 ALTER TABLE `order_status_transitions` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `orders`
--

DROP TABLE IF EXISTS `orders`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `orders` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `order_code` varchar(32) NOT NULL,
  `customer_user_id` bigint unsigned NOT NULL,
  `business_id` bigint unsigned DEFAULT NULL,
  `created_by_user_id` bigint unsigned NOT NULL,
  `assigned_driver_user_id` bigint unsigned DEFAULT NULL,
  `pickup_contact_name` varchar(120) NOT NULL,
  `pickup_contact_phone` varchar(24) NOT NULL,
  `pickup_address` varchar(255) NOT NULL,
  `pickup_latitude` decimal(10,7) DEFAULT NULL,
  `pickup_longitude` decimal(10,7) DEFAULT NULL,
  `delivery_contact_name` varchar(120) NOT NULL,
  `delivery_contact_phone` varchar(24) NOT NULL,
  `delivery_address` varchar(255) NOT NULL,
  `delivery_latitude` decimal(10,7) DEFAULT NULL,
  `delivery_longitude` decimal(10,7) DEFAULT NULL,
  `package_description` varchar(500) DEFAULT NULL,
  `package_weight_kg` decimal(8,2) DEFAULT NULL,
  `cod_amount` decimal(12,2) NOT NULL DEFAULT '0.00',
  `delivery_fee` decimal(12,2) DEFAULT NULL,
  `notes` varchar(1000) DEFAULT NULL,
  `status` enum('pending','matching','assigned','picked_up','in_transit','delivered','cancelled','failed') NOT NULL DEFAULT 'pending',
  `requested_pickup_at` datetime DEFAULT NULL,
  `delivered_at` datetime DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `sender_user_id` bigint unsigned DEFAULT NULL,
  `recipient_user_id` bigint unsigned DEFAULT NULL,
  `service_id` bigint unsigned DEFAULT '1',
  `pickup_address_id` bigint unsigned DEFAULT NULL,
  `delivery_address_id` bigint unsigned DEFAULT NULL,
  `base_price` decimal(12,2) DEFAULT '0.00',
  `additional_charges` decimal(12,2) DEFAULT '0.00',
  `total_price` decimal(12,2) DEFAULT '0.00',
  `current_status` varchar(50) DEFAULT 'pending_assignment',
  `cancelled_at` timestamp NULL DEFAULT NULL,
  `cancelled_reason` varchar(500) DEFAULT NULL,
  `cancelled_by` int DEFAULT NULL,
  `version` int DEFAULT '1',
  `pickup_proof_image` varchar(255) DEFAULT NULL,
  `delivery_proof_image` varchar(255) DEFAULT NULL,
  `payment_method` varchar(20) NOT NULL DEFAULT 'cod',
  `payment_status` varchar(20) NOT NULL DEFAULT 'unpaid',
  `food_subtotal` decimal(12,2) NOT NULL DEFAULT '0.00',
  `return_proof_image` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `order_code` (`order_code`),
  KEY `created_by_user_id` (`created_by_user_id`),
  KEY `business_id` (`business_id`),
  KEY `assigned_driver_user_id` (`assigned_driver_user_id`),
  KEY `idx_orders_customer_status` (`customer_user_id`,`current_status`),
  KEY `idx_orders_status_created` (`current_status`,`created_at` DESC),
  CONSTRAINT `orders_ibfk_1` FOREIGN KEY (`customer_user_id`) REFERENCES `users` (`id`),
  CONSTRAINT `orders_ibfk_2` FOREIGN KEY (`created_by_user_id`) REFERENCES `users` (`id`),
  CONSTRAINT `orders_ibfk_3` FOREIGN KEY (`business_id`) REFERENCES `businesses` (`id`),
  CONSTRAINT `orders_ibfk_4` FOREIGN KEY (`assigned_driver_user_id`) REFERENCES `driver_profiles` (`user_id`)
) ENGINE=InnoDB AUTO_INCREMENT=23 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `orders`
--

LOCK TABLES `orders` WRITE;
/*!40000 ALTER TABLE `orders` DISABLE KEYS */;
INSERT INTO `orders` VALUES (1,'SMAI-DEMO-0001',1,1,1,4,'Nguyễn Minh An','0900000002','12 Nguyễn Huệ, Quận 1, TP. Hồ Chí Minh',10.7736000,106.7030000,'Lê Thu Hà','0900000003','25 Lê Lợi, Quận 1, TP. Hồ Chí Minh',10.7721000,106.6980000,'Tài liệu mẫu',0.50,0.00,25000.00,'Dữ liệu minh họa để kiểm tra; không phải đơn giao thực tế.','assigned',NULL,NULL,'2026-10-29 09:14:47',NULL,NULL,1,NULL,NULL,0.00,0.00,0.00,'pending_assignment',NULL,NULL,NULL,1,NULL,NULL,'cod','unpaid',0.00,NULL),(2,'SM-20261127-0001-MW8R',17,NULL,17,NULL,'Le Hoàng vy','','25, Phường Thuận Giao, Thuận An, Bình Dương',10.8949000,106.7544000,'Hoai','','22, Phường Chánh Phú Hòa, Bến Cát, Bình Dương',10.8863000,106.7672000,'Chuyến xe di chuyển',1.00,0.00,33465.00,NULL,'matching',NULL,NULL,'2026-11-27 15:47:44',17,NULL,1,NULL,NULL,33465.00,0.00,33465.00,'searching_driver',NULL,NULL,NULL,1,NULL,NULL,'cod','unpaid',0.00,NULL),(3,'SM-20261127-0002-F4E5',17,NULL,17,NULL,'Le Hoàng vy','','11, Phường Lái Thiêu, Thuận An, Bình Dương',10.8949000,106.7544000,'Hoai','','11, Phường Tân Bình, Dĩ An, Bình Dương',10.8863000,106.7672000,'Tài Liệu',1.00,0.00,33465.00,NULL,'matching',NULL,NULL,'2026-11-27 15:50:43',17,NULL,1,NULL,NULL,33465.00,0.00,33465.00,'searching_driver',NULL,NULL,NULL,1,NULL,NULL,'cod','unpaid',0.00,NULL),(4,'SM-20261127-0003-1O16',17,NULL,17,NULL,'Le Hoàng vy','','11, Phường Thuận Giao, Thuận An, Bình Dương',10.8949000,106.7544000,'Hoai','','1111, Phường Chánh Phú Hòa, Bến Cát, Bình Dương',10.8863000,106.7672000,'Tài Liệu',1.00,0.00,33465.00,NULL,'matching',NULL,NULL,'2026-11-27 16:05:21',17,NULL,1,NULL,NULL,33465.00,0.00,33465.00,'searching_driver',NULL,NULL,NULL,1,NULL,NULL,'cod','unpaid',0.00,NULL),(5,'SM-20261127-0004-DZCJ',17,NULL,17,NULL,'Le Hoàng vy','','25, Phường Thuận Giao, Thuận An, Bình Dương',10.8949000,106.7544000,'Hoai','','23, Phường Bình Thắng, Dĩ An, Bình Dương',10.8863000,106.7672000,'Tài Liệu',1.00,0.00,33465.00,NULL,'matching',NULL,NULL,'2026-11-27 16:18:06',17,NULL,1,NULL,NULL,33465.00,0.00,33465.00,'searching_driver',NULL,NULL,NULL,1,NULL,NULL,'cod','unpaid',0.00,NULL),(6,'SM-20261127-0005-XBRP',17,NULL,17,4,'Le Hoàng vy','','An sơn 25, Thành phố Hồ Chí Minh',11.1528948,106.6245945,'Hoai','','11, Phường Thuận Giao, Thuận An, Bình Dương',10.8863000,106.7672000,'Tài Liệu',1.00,0.00,192410.00,NULL,'delivered',NULL,'2026-11-28 06:54:07','2026-11-27 16:53:46',17,NULL,1,6,NULL,192410.00,0.00,192410.00,'delivered',NULL,NULL,NULL,1,NULL,NULL,'cod','unpaid',0.00,NULL),(7,'SM-20261127-0001-4SNG',17,NULL,17,NULL,'Le Hoàng vy','','An sơn 25, Thành phố Hồ Chí Minh',11.1528186,106.6246746,'Vinh','','11, Phường Thuận Giao, Thuận An, Bình Dương',10.8863000,106.7672000,'Tài liệu',1.00,0.00,192350.00,NULL,'matching',NULL,NULL,'2026-11-27 17:04:09',17,NULL,1,6,NULL,192350.00,0.00,192350.00,'searching_driver',NULL,NULL,NULL,1,NULL,NULL,'cod','unpaid',0.00,NULL),(8,'SM-20261127-0002-UTBW',17,NULL,17,NULL,'Le Hoàng vy','','An sơn 25, Thành phố Hồ Chí Minh',11.1528128,106.6246882,'Hài','','111, Phường An Điền, Bến Cát, Bình Dương',10.8863000,106.7672000,'Đậu hủ',1.00,0.00,192345.00,NULL,'matching',NULL,NULL,'2026-11-27 17:07:01',17,NULL,1,6,NULL,192345.00,0.00,192345.00,'searching_driver',NULL,NULL,NULL,1,NULL,NULL,'cod','unpaid',0.00,NULL),(9,'SM-20261127-0003-LXUX',18,NULL,18,NULL,'vyle','','11, Thành phố Hồ Chí Minh',11.1528119,106.6247314,'Hu','','1111, Phường Tân Đông Hiệp, Dĩ An, Bình Dương',10.8863000,106.7672000,'Tài Liệu',1.00,0.00,192335.00,NULL,'matching',NULL,NULL,'2026-11-27 17:09:09',18,NULL,1,7,NULL,192335.00,0.00,192335.00,'searching_driver',NULL,NULL,NULL,1,NULL,NULL,'cod','unpaid',0.00,NULL),(10,'SM-20261128-0004-HVFV',19,NULL,19,4,'by','','1111, Thành phố Hồ Chí Minh',11.1528016,106.6246752,'Hoai','','11, Phường Tân Bình, Dĩ An, Bình Dương',10.8863000,106.7672000,'Tài Liệu',1.00,0.00,192340.00,NULL,'delivered',NULL,'2026-11-28 07:11:04','2026-11-28 00:09:09',19,NULL,1,8,NULL,192340.00,0.00,192340.00,'delivered',NULL,NULL,NULL,1,NULL,NULL,'cod','unpaid',0.00,NULL),(11,'SM-20261128-0005-IFIX',19,NULL,19,NULL,'by','','1111, Thành phố Hồ Chí Minh',11.1528182,106.6246835,'Hoài','','11, Phường Phú Thọ, Thủ Dầu Một, Bình Dương',10.8863000,106.7672000,'Tài Liệu',1.00,0.00,192350.00,NULL,'cancelled',NULL,NULL,'2026-11-28 00:28:06',19,NULL,1,8,NULL,192350.00,0.00,192350.00,'cancelled','2026-11-28 00:28:51','Thời gian chờ quá lâu',19,2,NULL,NULL,'cod','unpaid',0.00,NULL),(12,'SM-20261128-0006-MSVB',19,NULL,19,NULL,'by','','1111, Thành phố Hồ Chí Minh',10.8949000,106.7544000,'Hoai','','11, Phường Lái Thiêu, Thuận An, Bình Dương',10.8863000,106.7672000,'Tài Liệu',1.00,0.00,33465.00,NULL,'cancelled',NULL,NULL,'2026-11-28 00:29:48',19,NULL,1,8,NULL,33465.00,0.00,33465.00,'cancelled','2026-11-28 00:30:50','Nhập sai địa chỉ lấy hoặc giao',19,2,NULL,NULL,'cod','unpaid',0.00,NULL),(13,'SM-20261128-0007-GG7Z',19,NULL,19,4,'by','','1111, Thành phố Hồ Chí Minh',11.1528234,106.6246708,'vy','','11, Phường Lái Thiêu, Thuận An, Bình Dương',10.8863000,106.7672000,'Tài Liệu',1.00,0.00,192355.00,NULL,'delivered',NULL,'2026-11-28 07:50:34','2026-11-28 00:31:39',19,NULL,1,8,NULL,192355.00,0.00,192355.00,'delivered',NULL,NULL,NULL,1,NULL,NULL,'cod','unpaid',0.00,NULL),(14,'SM-20261128-0008-7HKQ',17,NULL,17,4,'Le Hoàng vy','','An sơn 25, Thành phố Hồ Chí Minh',11.1528182,106.6246835,'Hoai','','111, Phường Dĩ An, Dĩ An, Bình Dương',10.8863000,106.7672000,'Tài Liêu',1.00,0.00,192350.00,NULL,'delivered',NULL,'2026-11-28 08:04:09','2026-11-28 01:01:37',17,NULL,1,6,NULL,192350.00,0.00,192350.00,'delivered',NULL,NULL,NULL,1,NULL,NULL,'cod','unpaid',0.00,NULL),(15,'SM-20261208-0001-Z073',23,NULL,23,NULL,'Nam','','195 a, Phường Phú Lợi, Thủ Dầu Một, Bình Dương',NULL,NULL,'Cao Văn Anh','','256 a, Phường Bình An, Dĩ An, Bình Dương',NULL,NULL,'Quan',1.00,0.00,25000.00,NULL,'cancelled',NULL,NULL,'2026-12-08 17:06:36',23,NULL,1,NULL,NULL,25000.00,0.00,25000.00,'cancelled','2026-12-09 07:47:45','Không còn nhu cầu giao hàng',23,2,NULL,NULL,'cod','unpaid',0.00,NULL),(16,'SM-20261209-0002-V2XQ',23,NULL,23,24,'Nam','','Điểm lấy GPS (9.995399, 106.597076)',9.9953990,106.5970760,'Anh','','19/5, Xã Ba Tri, Tỉnh Vĩnh Long',10.0729285,106.5976522,'Quan',1.00,0.00,25000.00,NULL,'delivered',NULL,'2026-12-09 13:32:36','2026-12-09 03:26:50',23,NULL,1,NULL,NULL,25000.00,0.00,25000.00,'delivered',NULL,NULL,NULL,1,'/api/uploads/proofs/order-16-pickup-1796795573910-726170b7.png','/api/uploads/proofs/order-16-delivery-1796797956340-2b1b5152.png','cod','unpaid',0.00,NULL),(17,'SM-20261209-0003-6HNP',23,NULL,23,24,'Hành khách','','Điểm lấy GPS (9.995399, 106.597076)',9.9953990,106.5970760,'Hành khách','','19/5, Xã Ba Tri, Tỉnh Vĩnh Long',10.0729285,106.5976522,'[Đặt xe · Xe máy] Chuyến đi hành khách',1.00,0.00,25000.00,NULL,'delivered',NULL,'2026-12-09 15:37:13','2026-12-09 08:25:26',23,NULL,1,NULL,NULL,25000.00,0.00,25000.00,'delivered',NULL,NULL,NULL,1,NULL,NULL,'cod','unpaid',0.00,NULL),(18,'SM-20261209-0004-4FCN',23,NULL,23,NULL,'Anh','','Điểm đón GPS (9.995399, 106.597076)',9.9953990,106.5970760,'Anh','','19/5, Xã Ba Tri, Tỉnh Vĩnh Long',10.0729285,106.5976522,'[Đặt xe · Xe máy] Chuyến đi hành khách',1.00,0.00,21250.00,NULL,'matching',NULL,NULL,'2026-12-09 09:15:36',23,NULL,1,NULL,NULL,21250.00,0.00,21250.00,'searching_driver',NULL,NULL,NULL,1,NULL,NULL,'cod','unpaid',0.00,NULL),(19,'SM-20261209-0005-5BTP',23,2,23,NULL,'Nâu food','0869990493','256, Xã Tân Thủy, Tỉnh Vĩnh Long, Xã Tân Thủy, Tỉnh Vĩnh Long',10.0149980,106.5977720,'Anh','0562556945','Vị trí GPS (9.995399, 106.597076)',9.9953990,106.5970760,'[Đặt đồ ăn · Nâu food] 1x Cơm Chiên Gà (Tiền món: 35.000 đ)',1.00,35000.00,25000.00,NULL,'cancelled',NULL,NULL,'2026-12-09 15:15:25',23,NULL,1,NULL,NULL,25000.00,0.00,60000.00,'cancelled','2026-12-09 15:47:30','Muốn thay đổi loại dịch vụ',23,2,NULL,NULL,'cod','unpaid',0.00,NULL),(20,'SM-20261209-0006-N4TZ',23,2,23,NULL,'Nâu food','0869990493','256, Xã Tân Thủy, Tỉnh Vĩnh Long, Xã Tân Thủy, Tỉnh Vĩnh Long',10.0149980,106.5977720,'Anh','0562556945','Vị trí GPS (9.995399, 106.597076)',9.9953990,106.5970760,'[Đặt đồ ăn · Nâu food] 1x Cơm Chiên Gà (Tiền món: 35.000 đ)',1.00,35000.00,25000.00,NULL,'cancelled',NULL,NULL,'2026-12-09 15:15:46',23,NULL,1,NULL,NULL,25000.00,0.00,60000.00,'cancelled','2026-12-09 15:47:25','Không liên hệ được người nhận',23,2,NULL,NULL,'cod','unpaid',0.00,NULL),(21,'SM-20261209-0007-2OXT',23,2,23,NULL,'Nâu food','0869990493','256, Xã Tân Thủy, Tỉnh Vĩnh Long, Xã Tân Thủy, Tỉnh Vĩnh Long',10.0149980,106.5977720,'Anh','0562556945','Vị trí GPS (9.995399, 106.597076)',9.9953990,106.5970760,'[Đặt đồ ăn · Nâu food] 1x Cơm Chiên Gà (Tiền món: 35.000 đ)',1.00,35000.00,25000.00,NULL,'cancelled',NULL,NULL,'2026-12-09 15:16:18',23,NULL,1,NULL,NULL,25000.00,0.00,60000.00,'cancelled','2026-12-09 15:44:21','Lý do khác',23,2,NULL,NULL,'cod','unpaid',0.00,NULL),(22,'SM-20261209-0008-M1H0',23,2,23,24,'Nâu food','0869990493','256, Xã Tân Thủy, Tỉnh Vĩnh Long, Xã Tân Thủy, Tỉnh Vĩnh Long',10.0149980,106.5977720,'Anh','0562556945','Vị trí GPS (9.995399, 106.597076)',9.9953990,106.5970760,'[Đặt đồ ăn · Nâu food] 1x Cơm Chiên Gà (Tiền món: 35.000 đ)',1.00,35000.00,25000.00,NULL,'failed',NULL,NULL,'2026-12-09 15:31:41',23,NULL,1,NULL,NULL,25000.00,0.00,60000.00,'delivery_failed',NULL,NULL,NULL,1,'/api/uploads/proofs/order-22-pickup-1796833214906-86403c5b.png','/api/uploads/proofs/order-22-bomb-1796833255293-26c289fb.png','cod','unpaid',0.00,NULL);
/*!40000 ALTER TABLE `orders` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `password_resets`
--

DROP TABLE IF EXISTS `password_resets`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `password_resets` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `user_id` bigint unsigned NOT NULL,
  `token_hash` char(64) NOT NULL,
  `expires_at` datetime NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `user_id` (`user_id`),
  UNIQUE KEY `token_hash` (`token_hash`),
  CONSTRAINT `fk_password_reset_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=2 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `password_resets`
--

LOCK TABLES `password_resets` WRITE;
/*!40000 ALTER TABLE `password_resets` DISABLE KEYS */;
INSERT INTO `password_resets` VALUES (1,9,'c45e5c6f4515f3bb00797291f9d150d6b56492bbd8c19839b321d956fd86a633','2026-10-29 18:22:20','2026-10-29 10:22:19');
/*!40000 ALTER TABLE `password_resets` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `reviews`
--

DROP TABLE IF EXISTS `reviews`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `reviews` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `order_id` bigint unsigned NOT NULL,
  `reviewer_user_id` bigint unsigned NOT NULL,
  `reviewed_user_id` bigint unsigned NOT NULL,
  `rating` int NOT NULL,
  `comment` varchar(1000) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_review_order_reviewer` (`order_id`,`reviewer_user_id`),
  KEY `idx_review_reviewed_user` (`reviewed_user_id`,`created_at`),
  KEY `idx_review_order` (`order_id`),
  KEY `fk_review_reviewer` (`reviewer_user_id`),
  CONSTRAINT `fk_review_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_review_reviewed` FOREIGN KEY (`reviewed_user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_review_reviewer` FOREIGN KEY (`reviewer_user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=3 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `reviews`
--

LOCK TABLES `reviews` WRITE;
/*!40000 ALTER TABLE `reviews` DISABLE KEYS */;
INSERT INTO `reviews` VALUES (1,16,23,24,4,'Giao hàng nhanh','2026-12-09 07:26:06'),(2,17,23,24,5,'Lái xe an toàn','2026-12-09 08:50:33');
/*!40000 ALTER TABLE `reviews` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `service_pricing`
--

DROP TABLE IF EXISTS `service_pricing`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `service_pricing` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `service_type` enum('standard','express','overnight') NOT NULL DEFAULT 'standard',
  `city` varchar(100) NOT NULL,
  `min_weight_kg` decimal(8,2) NOT NULL DEFAULT '0.00',
  `max_weight_kg` decimal(8,2) NOT NULL DEFAULT '30.00',
  `base_fee` decimal(12,2) NOT NULL DEFAULT '0.00',
  `per_km_fee` decimal(8,2) NOT NULL DEFAULT '0.00',
  `included_distance_km` decimal(8,2) NOT NULL DEFAULT '0.00',
  `included_weight_kg` decimal(8,2) NOT NULL DEFAULT '0.00',
  `fee_per_kg` decimal(8,2) NOT NULL DEFAULT '0.00',
  `service_surcharge` decimal(12,2) NOT NULL DEFAULT '0.00',
  `bulky_surcharge` decimal(12,2) NOT NULL DEFAULT '0.00',
  `max_dimension_cm` decimal(8,2) DEFAULT NULL,
  `volume_divisor` decimal(8,2) DEFAULT NULL,
  `max_distance_km` decimal(8,2) NOT NULL DEFAULT '100.00',
  `estimated_hours` decimal(6,2) NOT NULL DEFAULT '24.00',
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `price_version` int unsigned NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `center_latitude` decimal(10,7) DEFAULT NULL,
  `center_longitude` decimal(10,7) DEFAULT NULL,
  `coverage_radius_km` decimal(8,2) DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_pricing_service_city_weight` (`service_type`,`city`,`min_weight_kg`,`max_weight_kg`),
  KEY `idx_pricing_active_city` (`is_active`,`city`)
) ENGINE=InnoDB AUTO_INCREMENT=2 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `service_pricing`
--

LOCK TABLES `service_pricing` WRITE;
/*!40000 ALTER TABLE `service_pricing` DISABLE KEYS */;
INSERT INTO `service_pricing` VALUES (1,'standard','Bình Dương',0.00,30.00,25000.00,5000.00,0.00,2.00,5000.00,0.00,0.00,NULL,6000.00,100.00,24.00,1,4,'2026-10-29 10:26:07','2026-12-09 13:23:22',10.8949000,106.7544000,50.00);
/*!40000 ALTER TABLE `service_pricing` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `support_messages`
--

DROP TABLE IF EXISTS `support_messages`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `support_messages` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `user_id` bigint unsigned NOT NULL,
  `sender_user_id` bigint unsigned NOT NULL,
  `sender_role` varchar(30) COLLATE utf8mb4_unicode_ci NOT NULL,
  `message` text COLLATE utf8mb4_unicode_ci NOT NULL,
  `is_read_by_user` tinyint(1) NOT NULL DEFAULT '0',
  `is_read_by_admin` tinyint(1) NOT NULL DEFAULT '0',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_support_user_time` (`user_id`,`created_at`),
  KEY `idx_support_admin_unread` (`is_read_by_admin`,`created_at`)
) ENGINE=InnoDB AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `support_messages`
--

LOCK TABLES `support_messages` WRITE;
/*!40000 ALTER TABLE `support_messages` DISABLE KEYS */;
INSERT INTO `support_messages` VALUES (1,24,24,'driver','Hỗ trợ đơn hàng hiện tại',1,1,'2026-12-09 17:27:27'),(2,24,25,'admin','sao v ạ',1,1,'2026-12-09 17:28:25'),(3,24,24,'driver','lỗi rút tiền kh đc',1,1,'2026-12-09 17:28:58');
/*!40000 ALTER TABLE `support_messages` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `system_settings`
--

DROP TABLE IF EXISTS `system_settings`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `system_settings` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `setting_key` varchar(100) NOT NULL,
  `setting_value` varchar(1000) NOT NULL,
  `setting_type` enum('string','integer','boolean','json') NOT NULL DEFAULT 'string',
  `description` varchar(500) DEFAULT NULL,
  `is_public` tinyint(1) NOT NULL DEFAULT '0',
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `setting_key` (`setting_key`),
  KEY `idx_settings_key` (`setting_key`)
) ENGINE=InnoDB AUTO_INCREMENT=33 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `system_settings`
--

LOCK TABLES `system_settings` WRITE;
/*!40000 ALTER TABLE `system_settings` DISABLE KEYS */;
INSERT INTO `system_settings` VALUES (1,'order_matching_timeout_seconds','1800','integer','Time to match order to driver',0,'2026-10-29 09:14:46'),(2,'driver_acceptance_timeout_seconds','300','integer','Time for driver to accept order',0,'2026-10-29 09:14:46'),(3,'max_delivery_distance_km','100','integer','Maximum delivery distance',0,'2026-10-29 09:14:46'),(4,'platform_fee_percentage','15','integer','Tỉ lệ chiết khấu giao hàng (%)',0,'2026-12-09 08:53:46'),(5,'min_driver_rating','3.5','string','Minimum driver rating to accept orders',0,'2026-10-29 09:14:46'),(6,'admin_notification_email','admin@shipmatch.local','string','Email for admin alerts',0,'2026-10-29 09:14:46'),(7,'phase6_7_orders_migration','1','integer','Phase 6-7 orders system migration applied',0,'2026-10-29 09:19:54'),(8,'order_cancellation_allowed_statuses','pending_assignment,searching_driver,driver_proposed,driver_assigned,driver_accepted','string','Statuses where order can be cancelled',0,'2026-10-29 09:19:54'),(14,'default_included_weight_kg','2','string','Khối lượng miễn phí mặc định (kg)',0,'2026-12-09 07:58:57'),(15,'default_fee_per_kg','5000','string','Phí vượt mỗi kg (VNĐ)',0,'2026-12-09 07:58:57'),(16,'default_volume_divisor','6000','string','Hệ số quy đổi thể tích (cm³/kg)',0,'2026-12-09 07:58:57'),(21,'ride_platform_fee_percentage','20','string','Phí sàn đặt xe (%)',0,'2026-12-09 08:53:46'),(32,'shop_platform_fee_percentage','5','string','Phí sàn cửa hàng mỗi món bán ra (%)',0,'2026-12-09 13:23:22');
/*!40000 ALTER TABLE `system_settings` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `user_coins`
--

DROP TABLE IF EXISTS `user_coins`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `user_coins` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `user_id` bigint unsigned NOT NULL,
  `balance` int NOT NULL DEFAULT '0',
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `user_id` (`user_id`)
) ENGINE=InnoDB AUTO_INCREMENT=21 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `user_coins`
--

LOCK TABLES `user_coins` WRITE;
/*!40000 ALTER TABLE `user_coins` DISABLE KEYS */;
INSERT INTO `user_coins` VALUES (1,23,0,'2026-12-09 15:01:59');
/*!40000 ALTER TABLE `user_coins` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `user_notifications`
--

DROP TABLE IF EXISTS `user_notifications`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `user_notifications` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `user_id` bigint unsigned NOT NULL,
  `role` varchar(30) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `type` varchar(40) COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'info',
  `title` varchar(180) COLLATE utf8mb4_unicode_ci NOT NULL,
  `body` varchar(500) COLLATE utf8mb4_unicode_ci NOT NULL,
  `order_id` bigint unsigned DEFAULT NULL,
  `is_read` tinyint(1) NOT NULL DEFAULT '0',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_user_notif_lookup` (`user_id`,`is_read`,`created_at`)
) ENGINE=InnoDB AUTO_INCREMENT=33 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `user_notifications`
--

LOCK TABLES `user_notifications` WRITE;
/*!40000 ALTER TABLE `user_notifications` DISABLE KEYS */;
INSERT INTO `user_notifications` VALUES (1,19,'customer','warning','Đã hủy đơn (SM-20261128-0005-IFIX)','Tài Liệu',11,0,'2026-12-09 16:56:32'),(2,19,'customer','warning','Đã hủy đơn (SM-20261128-0006-MSVB)','Tài Liệu',12,0,'2026-12-09 16:56:32'),(3,19,'customer','success','Giao thành công (SM-20261128-0007-GG7Z)','Tài Liệu',13,0,'2026-12-09 16:56:32'),(4,4,'driver','wallet','Giao thành công (SM-20261128-0007-GG7Z)','Cước chuyến: 192.355 đ',13,0,'2026-12-09 16:56:32'),(5,17,'customer','success','Giao thành công (SM-20261128-0008-7HKQ)','Tài Liêu',14,0,'2026-12-09 16:56:32'),(6,4,'driver','wallet','Giao thành công (SM-20261128-0008-7HKQ)','Cước chuyến: 192.350 đ',14,0,'2026-12-09 16:56:32'),(7,23,'customer','warning','Đã hủy đơn (SM-20261208-0001-Z073)','Quan',15,1,'2026-12-09 16:56:32'),(8,23,'customer','success','Giao thành công (SM-20261209-0002-V2XQ)','Quan',16,1,'2026-12-09 16:56:32'),(9,24,'driver','wallet','Giao thành công (SM-20261209-0002-V2XQ)','Cước chuyến: 25.000 đ',16,1,'2026-12-09 16:56:32'),(10,23,'customer','success','Giao thành công (SM-20261209-0003-6HNP)','[Đặt xe · Xe máy] Chuyến đi hành khách',17,1,'2026-12-09 16:56:32'),(11,24,'driver','wallet','Giao thành công (SM-20261209-0003-6HNP)','Cước chuyến: 25.000 đ',17,1,'2026-12-09 16:56:32'),(12,23,'customer','order','Đơn hàng đang xử lý (SM-20261209-0004-4FCN)','[Đặt xe · Xe máy] Chuyến đi hành khách',18,1,'2026-12-09 16:56:32'),(13,23,'customer','warning','Đã hủy đơn (SM-20261209-0005-5BTP)','[Đặt đồ ăn · Nâu food] 1x Cơm Chiên Gà (Tiền món: 35.000 đ)',19,1,'2026-12-09 16:56:32'),(14,26,'business','warning','Đơn đặt món SM-20261209-0005-5BTP · Đã hủy đơn','[Đặt đồ ăn · Nâu food] 1x Cơm Chiên Gà (Tiền món: 35.000 đ)',19,0,'2026-12-09 16:56:32'),(15,23,'customer','warning','Đã hủy đơn (SM-20261209-0006-N4TZ)','[Đặt đồ ăn · Nâu food] 1x Cơm Chiên Gà (Tiền món: 35.000 đ)',20,1,'2026-12-09 16:56:32'),(16,26,'business','warning','Đơn đặt món SM-20261209-0006-N4TZ · Đã hủy đơn','[Đặt đồ ăn · Nâu food] 1x Cơm Chiên Gà (Tiền món: 35.000 đ)',20,0,'2026-12-09 16:56:32'),(17,23,'customer','warning','Đã hủy đơn (SM-20261209-0007-2OXT)','[Đặt đồ ăn · Nâu food] 1x Cơm Chiên Gà (Tiền món: 35.000 đ)',21,1,'2026-12-09 16:56:32'),(18,26,'business','warning','Đơn đặt món SM-20261209-0007-2OXT · Đã hủy đơn','[Đặt đồ ăn · Nâu food] 1x Cơm Chiên Gà (Tiền món: 35.000 đ)',21,0,'2026-12-09 16:56:32'),(19,23,'customer','warning','Giao thất bại (SM-20261209-0008-M1H0)','[Đặt đồ ăn · Nâu food] 1x Cơm Chiên Gà (Tiền món: 35.000 đ)',22,1,'2026-12-09 16:56:32'),(20,26,'business','warning','Đơn đặt món SM-20261209-0008-M1H0 · Giao thất bại','[Đặt đồ ăn · Nâu food] 1x Cơm Chiên Gà (Tiền món: 35.000 đ)',22,0,'2026-12-09 16:56:32'),(21,24,'driver','warning','Giao thất bại (SM-20261209-0008-M1H0)','Cước chuyến: 25.000 đ',22,1,'2026-12-09 16:56:32'),(22,24,NULL,'success','Cộng +20.000 đ vào ví','Thu nhập giao đơn SM-20261209-0002-V2XQ (đã trừ 20% chiết khấu) · Số dư: 20.000 đ.',NULL,1,'2026-12-09 17:01:07'),(23,4,NULL,'success','Cộng +153.880 đ vào ví','Thu nhập giao đơn SM-20261128-0008-7HKQ (đã trừ 20% chiết khấu) · Số dư: 153.880 đ.',NULL,0,'2026-12-09 17:01:07'),(24,4,NULL,'success','Cộng +153.884 đ vào ví','Thu nhập giao đơn SM-20261128-0007-GG7Z (đã trừ 20% chiết khấu) · Số dư: 307.764 đ.',NULL,0,'2026-12-09 17:01:07'),(25,4,NULL,'success','Cộng +153.872 đ vào ví','Thu nhập giao đơn SM-20261128-0004-HVFV (đã trừ 20% chiết khấu) · Số dư: 461.636 đ.',NULL,0,'2026-12-09 17:01:07'),(26,4,NULL,'success','Cộng +153.928 đ vào ví','Thu nhập giao đơn SM-20261127-0005-XBRP (đã trừ 20% chiết khấu) · Số dư: 615.564 đ.',NULL,0,'2026-12-09 17:01:07'),(27,24,NULL,'success','Cộng +20.000 đ vào ví','Thu nhập giao đơn SM-20261209-0003-6HNP · Số dư: 40.000 đ.',NULL,1,'2026-12-09 17:01:07'),(28,24,NULL,'success','Nạp tiền thành công +10.000 đ','Nạp tiền vào ví - POS82607307024 · Số dư: 50.000 đ.',NULL,1,'2026-12-09 17:01:07'),(29,24,NULL,'success','Cộng +33.250 đ vào ví','Hoàn tiền trả quán do khách bom đơn SM-20261209-0008-M1H0 · Số dư: 83.250 đ.',NULL,1,'2026-12-09 17:01:07'),(30,24,'driver','info','CSKH vừa phản hồi tin nhắn của bạn','sao v ạ',NULL,0,'2026-12-09 17:28:25'),(31,24,'driver','wallet','Trừ 10.000 đ — Yêu cầu rút tiền','Rút về MB Bank (PhamHuuTien). Số dư còn lại: 73.250 đ.',NULL,0,'2026-12-09 17:30:24'),(32,24,NULL,'success','Rút tiền thành công 10.000 đ','Yêu cầu rút tiền về MB Bank (6505157714) đã được duyệt thành công.',NULL,0,'2026-12-09 17:48:16');
/*!40000 ALTER TABLE `user_notifications` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `users`
--

DROP TABLE IF EXISTS `users`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `users` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `full_name` varchar(120) NOT NULL,
  `email` varchar(254) NOT NULL,
  `password_hash` varchar(255) NOT NULL,
  `role` enum('customer','business','employee','driver','admin') NOT NULL DEFAULT 'customer',
  `status` enum('active','disabled') NOT NULL DEFAULT 'active',
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `phone` varchar(24) DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `email` (`email`)
) ENGINE=InnoDB AUTO_INCREMENT=27 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `users`
--

LOCK TABLES `users` WRITE;
/*!40000 ALTER TABLE `users` DISABLE KEYS */;
INSERT INTO `users` VALUES (1,'Nguyễn Minh An','customer@shipmatch.local','$scrypt$16384$8$1$4fzqj+BGPXfzeJyOSesHwQ==$5frj/jiZWIJyigANNtd8uGjZMBjlk9lRWYmzLcHZNdc=','customer','active','2026-10-26 01:25:11','2026-10-27 06:13:55',NULL),(2,'Công ty Mẫu ShipMatch','business@shipmatch.local','$scrypt$16384$8$1$4fzqj+BGPXfzeJyOSesHwQ==$5frj/jiZWIJyigANNtd8uGjZMBjlk9lRWYmzLcHZNdc=','business','active','2026-10-26 01:25:11','2026-10-27 06:13:55',NULL),(3,'Nhân viên Công ty Mẫu','employee@shipmatch.local','$scrypt$16384$8$1$4fzqj+BGPXfzeJyOSesHwQ==$5frj/jiZWIJyigANNtd8uGjZMBjlk9lRWYmzLcHZNdc=','employee','active','2026-10-26 01:25:11','2026-10-27 06:13:55',NULL),(4,'Trần Văn Tài','driver@shipmatch.local','$scrypt$16384$8$1$4fzqj+BGPXfzeJyOSesHwQ==$5frj/jiZWIJyigANNtd8uGjZMBjlk9lRWYmzLcHZNdc=','driver','active','2026-10-26 01:25:11','2026-10-27 06:13:55',NULL),(5,'Quản trị ShipMatch','admin@shipmatch.local','$scrypt$16384$8$1$4fzqj+BGPXfzeJyOSesHwQ==$5frj/jiZWIJyigANNtd8uGjZMBjlk9lRWYmzLcHZNdc=','admin','active','2026-10-26 01:25:11','2026-10-27 06:13:55',NULL),(7,'vyle','vyle@gmail.com','$scrypt$16384$8$1$arUHcZZ8W70eCsRWJ1Xpyg==$9J04kuNBXIQAbXaFsdROMMbH9BrxcGLG6BHvnZLCeO4=','customer','active','2026-10-26 02:22:55','2026-10-27 06:13:55',NULL),(9,'le hoang vy','vyle1@gmail.com','$scrypt$16384$8$1$1DBlTgp+xpb37IvhD+WoyQ==$xf1Jfqp1TiOWortl88TsYpaeEi+RcaNcbw5eACHnlro=','customer','active','2026-10-27 03:07:01','2026-10-27 06:13:55',NULL),(15,'vyle','vyle2@gmail.com','$2a$12$zQqm8H.AuessnWsvFRf7xei1nTPM0J31h.khnM0PZ2fxdnuyYYQPC','customer','active','2026-10-29 10:23:12','2026-10-29 10:23:12',NULL),(16,'Le Thanh Hoai','lethanhhoai@gmail.com','$2a$12$hSrqQYz9W4gmHanNmEefpOXz7a4shG6gOeKjswSk4rykXtMrp5Khi','driver','active','2026-11-27 10:39:49','2026-11-27 10:53:43',NULL),(17,'Le Hoàng vy','levanvy@gmail.com','$2a$12$/qo1wsNsYL8IkuoH9Z5hY.hALpnNkugguZ5FI0awmB3V9XLV/3oda','customer','active','2026-11-27 12:46:29','2026-11-27 12:46:29',NULL),(18,'vyle','1111@gmail.com','$2a$12$EwyKGpCNuyEyFxUUGoYMpODAkW4HwOkryw3HFZ/lY5fsrdcaqhK1y','customer','active','2026-11-27 17:08:22','2026-11-27 17:08:22',NULL),(19,'by','by123@gmai.com','$2a$12$0ieYhr62Lq7WVEsrclug5uAXDC2HjvdUjI2cthdojO7IRMCejgA0S','customer','active','2026-11-28 00:08:21','2026-11-28 00:08:21',NULL),(20,'vy','lele@gmail.com','$2a$12$Q/6tDqPAYhOgPx6sMbEIKePzfCAXZ8/xMqJbjvFrFlpiW6eUBVQbi','customer','active','2026-12-07 13:07:23','2026-12-07 13:07:23',NULL),(22,'vy','lele1@gmail.com','$2a$12$wPs1Kv684V5l9H4Q2KWdMOaGrEKHhWRJExvObaD1mbLBr1ypkRD/6','customer','active','2026-12-07 13:08:41','2026-12-07 13:08:41',NULL),(23,'Anh@gmail.com','anh@gmail.com','$2a$12$Xw0Ck9meVbilqJIExA1cp.XX5jKUgG72RQgAjc8ZtmUbr4J2D3dJi','customer','active','2026-12-08 16:19:45','2026-12-08 16:19:45','0562556945'),(24,'shipper','shipper@gmail.com','$2a$12$tsBUDGSAp/6gSFDTqquaHuj7It/Lfhq7mdBxSq0/QxYSaBceI6FTK','driver','active','2026-12-09 02:01:32','2026-12-09 02:05:48','0562558745'),(25,'admin','admin@gmail.com','$2a$12$AHIeNnZQTWlsdbe2dSAs5e1AfyF4NIsvRmLzbNN5/M1mUi6.KEw6e','admin','active','2026-12-09 02:05:38','2026-12-09 02:05:38','0562559645'),(26,'Cao Văn Nam','nam@gmail.com','$2a$12$J4d3r0/0OOOCiEnE5xYF2OEbdKB3OEWDYtUJ3./hmQvKaW56Ceoz6','business','active','2026-12-09 12:10:21','2026-12-09 12:10:21','0869990493');
/*!40000 ALTER TABLE `users` ENABLE KEYS */;
UNLOCK TABLES;
/*!50003 SET @saved_cs_client      = @@character_set_client */ ;
/*!50003 SET @saved_cs_results     = @@character_set_results */ ;
/*!50003 SET @saved_col_connection = @@collation_connection */ ;
/*!50003 SET character_set_client  = utf8mb4 */ ;
/*!50003 SET character_set_results = utf8mb4 */ ;
/*!50003 SET collation_connection  = utf8mb4_0900_ai_ci */ ;
/*!50003 SET @saved_sql_mode       = @@sql_mode */ ;
/*!50003 SET sql_mode              = 'NO_AUTO_VALUE_ON_ZERO' */ ;
DELIMITER ;;
/*!50003 CREATE*/ /*!50017 DEFINER=`root`@`localhost`*/ /*!50003 TRIGGER `after_user_insert_create_wallet` AFTER INSERT ON `users` FOR EACH ROW BEGIN
  INSERT INTO wallets (user_id, balance, status)
  VALUES (NEW.id, 0.00, 'active');
END */;;
DELIMITER ;
/*!50003 SET sql_mode              = @saved_sql_mode */ ;
/*!50003 SET character_set_client  = @saved_cs_client */ ;
/*!50003 SET character_set_results = @saved_cs_results */ ;
/*!50003 SET collation_connection  = @saved_col_connection */ ;

--
-- Table structure for table `vehicles`
--

DROP TABLE IF EXISTS `vehicles`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `vehicles` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `driver_user_id` bigint unsigned NOT NULL,
  `vehicle_type` enum('motorbike','car','van','truck','other') NOT NULL,
  `plate_number` varchar(20) NOT NULL,
  `brand` varchar(50) DEFAULT NULL,
  `model` varchar(50) DEFAULT NULL,
  `year` int DEFAULT NULL,
  `registration_number` varchar(50) DEFAULT NULL,
  `max_weight_kg` decimal(8,2) DEFAULT NULL,
  `insurance_expiry_date` date DEFAULT NULL,
  `last_inspection_date` date DEFAULT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `review_status` enum('pending','approved','rejected') NOT NULL DEFAULT 'pending',
  `review_note` varchar(500) DEFAULT NULL,
  `reviewed_by_user_id` bigint unsigned DEFAULT NULL,
  `reviewed_at` datetime DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `plate_number` (`plate_number`),
  KEY `idx_vehicles_driver_active` (`driver_user_id`,`is_active`,`review_status`),
  KEY `fk_vehicle_reviewer` (`reviewed_by_user_id`),
  CONSTRAINT `fk_vehicle_driver` FOREIGN KEY (`driver_user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_vehicle_reviewer` FOREIGN KEY (`reviewed_by_user_id`) REFERENCES `users` (`id`) ON DELETE SET NULL
) ENGINE=InnoDB AUTO_INCREMENT=7 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `vehicles`
--

LOCK TABLES `vehicles` WRITE;
/*!40000 ALTER TABLE `vehicles` DISABLE KEYS */;
INSERT INTO `vehicles` VALUES (1,4,'motorbike','59X1-TEST',NULL,NULL,NULL,NULL,NULL,NULL,NULL,1,'approved',NULL,NULL,NULL,'2026-10-27 06:14:01','2026-10-27 06:14:01'),(5,16,'motorbike','71K-119097',NULL,NULL,NULL,NULL,NULL,NULL,NULL,1,'approved',NULL,5,'2026-11-27 17:53:43','2026-11-27 10:53:43','2026-11-27 10:53:43'),(6,24,'motorbike','61C246071',NULL,NULL,NULL,NULL,NULL,NULL,NULL,1,'approved',NULL,25,'2026-12-09 09:05:48','2026-12-09 02:05:48','2026-12-09 02:05:48');
/*!40000 ALTER TABLE `vehicles` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `vnpay_transactions`
--

DROP TABLE IF EXISTS `vnpay_transactions`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `vnpay_transactions` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `user_id` bigint unsigned NOT NULL,
  `wallet_transaction_id` bigint unsigned DEFAULT NULL,
  `txn_ref` varchar(100) NOT NULL,
  `amount` decimal(12,2) NOT NULL,
  `bank_code` varchar(20) DEFAULT NULL,
  `bank_tran_no` varchar(100) DEFAULT NULL,
  `card_type` varchar(20) DEFAULT NULL,
  `order_info` varchar(255) NOT NULL,
  `pay_date` datetime DEFAULT NULL,
  `response_code` varchar(10) DEFAULT NULL,
  `transaction_no` varchar(100) DEFAULT NULL,
  `transaction_status` varchar(10) DEFAULT NULL,
  `secure_hash` varchar(255) DEFAULT NULL,
  `status` enum('pending','success','failed','cancelled') NOT NULL DEFAULT 'pending',
  `raw_response` text,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `txn_ref` (`txn_ref`),
  KEY `idx_vnpay_user_created` (`user_id`,`created_at` DESC),
  KEY `idx_vnpay_status` (`status`),
  KEY `fk_vnpay_wallet_transaction` (`wallet_transaction_id`),
  KEY `idx_vnpay_txn_ref` (`txn_ref`),
  CONSTRAINT `fk_vnpay_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_vnpay_wallet_transaction` FOREIGN KEY (`wallet_transaction_id`) REFERENCES `wallet_transactions` (`id`) ON DELETE SET NULL
) ENGINE=InnoDB AUTO_INCREMENT=10 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `vnpay_transactions`
--

LOCK TABLES `vnpay_transactions` WRITE;
/*!40000 ALTER TABLE `vnpay_transactions` DISABLE KEYS */;
INSERT INTO `vnpay_transactions` VALUES (1,20,NULL,'SM179665310267920',50000.00,NULL,NULL,NULL,'Nạp tiền vào ví ShipMatch - 50.000đ',NULL,NULL,NULL,NULL,NULL,'pending',NULL,'2026-12-07 14:18:41','2026-12-07 14:18:41'),(2,20,NULL,'SM179665312168320',200000.00,NULL,NULL,NULL,'Nạp tiền vào ví ShipMatch - 200.000đ',NULL,NULL,NULL,NULL,NULL,'pending',NULL,'2026-12-07 14:18:41','2026-12-07 14:18:41'),(3,23,NULL,'SM179680250163723',50000.00,NULL,NULL,NULL,'Nạp tiền vào ví ShipMatch - 50.000đ',NULL,NULL,NULL,NULL,NULL,'pending',NULL,'2026-12-09 07:48:21','2026-12-09 07:48:21'),(4,24,NULL,'POS82514525024',10000.00,NULL,NULL,NULL,'Nạp tiền vào ví ShipMatch qua PayOS - 10.000đ',NULL,NULL,NULL,NULL,NULL,'pending',NULL,'2026-12-09 14:05:45','2026-12-09 14:05:45'),(5,24,NULL,'POS82540940324',10000.00,NULL,NULL,NULL,'Nạp tiền vào ví ShipMatch qua PayOS - 10.000đ',NULL,NULL,NULL,NULL,NULL,'pending',NULL,'2026-12-09 14:10:09','2026-12-09 14:10:09'),(6,24,NULL,'POS82555923924',10000.00,NULL,NULL,NULL,'Nạp tiền vào ví ShipMatch qua PayOS - 10.000đ',NULL,NULL,NULL,NULL,NULL,'pending',NULL,'2026-12-09 14:12:39','2026-12-09 14:12:39'),(7,24,NULL,'POS82582138324',10000.00,NULL,NULL,NULL,'Nạp tiền vào ví ShipMatch qua PayOS - 10.000đ',NULL,NULL,NULL,NULL,NULL,'pending',NULL,'2026-12-09 14:17:01','2026-12-09 14:17:01'),(8,24,NULL,'POS82585702124',10000.00,NULL,NULL,NULL,'Nạp tiền vào ví ShipMatch qua PayOS - 10.000đ',NULL,NULL,NULL,NULL,NULL,'pending',NULL,'2026-12-09 14:17:37','2026-12-09 14:17:37'),(9,24,8,'POS82607307024',10000.00,NULL,NULL,NULL,'Nạp tiền vào ví ShipMatch qua PayOS - 10.000đ',NULL,'00',NULL,'00',NULL,'success','{\"code\":\"00\",\"desc\":\"success\",\"data\":{\"id\":\"19d31d668e584704b83f0a6493615597\",\"orderCode\":82607307024,\"amount\":10000,\"amountPaid\":10000,\"amountRemaining\":0,\"status\":\"PAID\",\"createdAt\":\"2026-12-09T21:21:16+07:00\",\"transactions\":[{\"accountNumber\":\"29454371\",\"amount\":10000,\"counterAccountBankId\":null,\"counterAccountBankName\":\"TMCP Dau tu va Phat trien Viet Nam\",\"counterAccountName\":\"PHAM HUU TIEN\",\"counterAccountNumber\":\"6505157714\",\"description\":\"CSC2HS3SGT9 Nap vi SM 82607307024 GD 6343BIDVELQWNK4D 091226-21:22:19\",\"reference\":\"2501\",\"transactionDateTime\":\"2026-12-09T21:22:20+07:00\",\"virtualAccountName\":\"LE HOANG VY\",\"virtualAccountNumber\":\"LOCCASS000342969\"}],\"canceledAt\":null,\"cancellationReason\":null},\"signature\":\"c4ac56ac8c2e9a324f63ae7479c5e16ecf00912789260dfcb86264ffbe8bff5b\"}','2026-12-09 14:21:13','2026-12-09 14:22:18');
/*!40000 ALTER TABLE `vnpay_transactions` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `wallet_transactions`
--

DROP TABLE IF EXISTS `wallet_transactions`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `wallet_transactions` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `wallet_id` bigint unsigned NOT NULL,
  `transaction_type` enum('deposit','withdraw','payment','refund','bonus') NOT NULL,
  `amount` decimal(12,2) NOT NULL,
  `balance_before` decimal(12,2) NOT NULL,
  `balance_after` decimal(12,2) NOT NULL,
  `description` varchar(500) DEFAULT NULL,
  `reference_type` enum('order','payment','vnpay','admin') DEFAULT NULL,
  `reference_id` bigint unsigned DEFAULT NULL,
  `status` enum('pending','completed','failed','cancelled') NOT NULL DEFAULT 'pending',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_wallet_transactions_wallet` (`wallet_id`,`created_at` DESC),
  KEY `idx_wallet_transactions_status` (`status`),
  KEY `idx_wallet_transactions_type_status` (`transaction_type`,`status`),
  CONSTRAINT `fk_wallet_transaction_wallet` FOREIGN KEY (`wallet_id`) REFERENCES `wallets` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=11 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `wallet_transactions`
--

LOCK TABLES `wallet_transactions` WRITE;
/*!40000 ALTER TABLE `wallet_transactions` DISABLE KEYS */;
INSERT INTO `wallet_transactions` VALUES (2,19,'deposit',20000.00,0.00,20000.00,'Thu nhập giao đơn SM-20261209-0002-V2XQ (đã trừ 20% chiết khấu)','order',16,'completed','2026-12-09 06:53:17'),(3,6,'deposit',153880.00,0.00,153880.00,'Thu nhập giao đơn SM-20261128-0008-7HKQ (đã trừ 20% chiết khấu)','order',14,'completed','2026-12-09 06:53:17'),(4,6,'deposit',153884.00,153880.00,307764.00,'Thu nhập giao đơn SM-20261128-0007-GG7Z (đã trừ 20% chiết khấu)','order',13,'completed','2026-12-09 06:53:17'),(5,6,'deposit',153872.00,307764.00,461636.00,'Thu nhập giao đơn SM-20261128-0004-HVFV (đã trừ 20% chiết khấu)','order',10,'completed','2026-12-09 06:53:17'),(6,6,'deposit',153928.00,461636.00,615564.00,'Thu nhập giao đơn SM-20261127-0005-XBRP (đã trừ 20% chiết khấu)','order',6,'completed','2026-12-09 06:53:17'),(7,19,'deposit',20000.00,20000.00,40000.00,'Thu nhập giao đơn SM-20261209-0003-6HNP','order',17,'completed','2026-12-09 08:37:13'),(8,19,'deposit',10000.00,40000.00,50000.00,'Nạp tiền vào ví - POS82607307024','vnpay',9,'completed','2026-12-09 14:22:18'),(9,19,'deposit',33250.00,50000.00,83250.00,'Hoàn tiền trả quán do khách bom đơn SM-20261209-0008-M1H0','order',22,'completed','2026-12-09 16:20:55'),(10,19,'withdraw',10000.00,83250.00,73250.00,'Yêu cầu rút tiền về MB Bank - PhamHuuTien','admin',NULL,'completed','2026-12-09 17:30:24');
/*!40000 ALTER TABLE `wallet_transactions` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `wallets`
--

DROP TABLE IF EXISTS `wallets`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `wallets` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `user_id` bigint unsigned NOT NULL,
  `balance` decimal(12,2) NOT NULL DEFAULT '0.00',
  `status` enum('active','locked','suspended') NOT NULL DEFAULT 'active',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `user_id` (`user_id`),
  KEY `idx_wallets_status` (`status`),
  CONSTRAINT `fk_wallet_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=37 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `wallets`
--

LOCK TABLES `wallets` WRITE;
/*!40000 ALTER TABLE `wallets` DISABLE KEYS */;
INSERT INTO `wallets` VALUES (1,18,0.00,'active','2026-12-07 12:59:04','2026-12-07 12:59:04'),(2,5,0.00,'active','2026-12-07 12:59:04','2026-12-07 12:59:04'),(3,2,0.00,'active','2026-12-07 12:59:04','2026-12-07 12:59:04'),(4,19,0.00,'active','2026-12-07 12:59:04','2026-12-07 12:59:04'),(5,1,0.00,'active','2026-12-07 12:59:04','2026-12-07 13:59:06'),(6,4,615564.00,'active','2026-12-07 12:59:04','2026-12-09 06:53:17'),(7,3,0.00,'active','2026-12-07 12:59:04','2026-12-07 12:59:04'),(8,16,0.00,'active','2026-12-07 12:59:04','2026-12-07 12:59:04'),(9,17,0.00,'active','2026-12-07 12:59:04','2026-12-07 12:59:04'),(10,7,0.00,'active','2026-12-07 12:59:04','2026-12-07 12:59:04'),(11,9,0.00,'active','2026-12-07 12:59:04','2026-12-07 12:59:04'),(12,15,0.00,'active','2026-12-07 12:59:04','2026-12-07 12:59:04'),(16,20,0.00,'active','2026-12-07 13:07:23','2026-12-07 13:07:23'),(17,22,0.00,'active','2026-12-07 13:08:41','2026-12-07 13:08:41'),(18,23,0.00,'active','2026-12-08 16:19:45','2026-12-08 16:19:45'),(19,24,73250.00,'active','2026-12-09 02:01:32','2026-12-09 17:30:24'),(20,25,0.00,'active','2026-12-09 02:05:38','2026-12-09 02:05:38'),(27,26,0.00,'active','2026-12-09 12:10:21','2026-12-09 12:10:21');
/*!40000 ALTER TABLE `wallets` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `withdrawal_requests`
--

DROP TABLE IF EXISTS `withdrawal_requests`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `withdrawal_requests` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `user_id` bigint unsigned NOT NULL,
  `wallet_id` bigint unsigned NOT NULL,
  `wallet_transaction_id` bigint unsigned DEFAULT NULL,
  `bank_name` varchar(100) NOT NULL,
  `account_number` varchar(50) NOT NULL,
  `account_holder` varchar(120) NOT NULL,
  `amount` decimal(12,2) NOT NULL,
  `status` enum('pending','approved','rejected') NOT NULL DEFAULT 'pending',
  `admin_note` varchar(500) DEFAULT NULL,
  `reviewed_by_user_id` bigint unsigned DEFAULT NULL,
  `reviewed_at` timestamp NULL DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_withdrawal_user_status` (`user_id`,`status`),
  KEY `idx_withdrawal_status_created` (`status`,`created_at` DESC),
  KEY `fk_withdrawal_wallet` (`wallet_id`),
  CONSTRAINT `fk_withdrawal_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_withdrawal_wallet` FOREIGN KEY (`wallet_id`) REFERENCES `wallets` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=2 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `withdrawal_requests`
--

LOCK TABLES `withdrawal_requests` WRITE;
/*!40000 ALTER TABLE `withdrawal_requests` DISABLE KEYS */;
INSERT INTO `withdrawal_requests` VALUES (1,24,19,10,'MB Bank','6505157714','PHAM HUU TIEN',10000.00,'approved','Admin đã chuyển khoản',25,'2026-12-09 17:48:16','2026-12-09 17:30:24');
/*!40000 ALTER TABLE `withdrawal_requests` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Dumping routines for database 'ghdnt'
--
/*!40103 SET TIME_ZONE=@OLD_TIME_ZONE */;

/*!40101 SET SQL_MODE=@OLD_SQL_MODE */;
/*!40014 SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS */;
/*!40014 SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS */;
/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
/*!40111 SET SQL_NOTES=@OLD_SQL_NOTES */;

-- Dump completed on 2026-12-10  1:27:45
