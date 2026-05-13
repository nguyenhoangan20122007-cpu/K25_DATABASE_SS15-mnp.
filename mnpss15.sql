CREATE DATABASE ss15_social_network_db;
USE ss15_social_network_db;

-- 1. TABLE USERS

CREATE TABLE users (
    user_id INT PRIMARY KEY AUTO_INCREMENT,
    username VARCHAR(50) NOT NULL UNIQUE,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);


-- 2. TABLE POSTS

CREATE TABLE posts (
    post_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    content TEXT NOT NULL,

    like_count INT DEFAULT 0,
    comment_count INT DEFAULT 0,

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_posts_users
    FOREIGN KEY (user_id)
    REFERENCES users(user_id)
);

-- FULLTEXT SEARCH

ALTER TABLE posts
ADD FULLTEXT(content);

-- 3. TABLE COMMENTS

CREATE TABLE comments (
    comment_id INT PRIMARY KEY AUTO_INCREMENT,
    post_id INT NOT NULL,
    user_id INT NOT NULL,
    content TEXT NOT NULL,

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_comments_posts
    FOREIGN KEY (post_id)
    REFERENCES posts(post_id),

    CONSTRAINT fk_comments_users
    FOREIGN KEY (user_id)
    REFERENCES users(user_id)
);


-- 4. TABLE LIKES

CREATE TABLE likes (
    like_id INT PRIMARY KEY AUTO_INCREMENT,

    user_id INT NOT NULL,
    post_id INT NOT NULL,

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT uq_user_post
    UNIQUE(user_id, post_id),

    CONSTRAINT fk_likes_users
    FOREIGN KEY (user_id)
    REFERENCES users(user_id),

    CONSTRAINT fk_likes_posts
    FOREIGN KEY (post_id)
    REFERENCES posts(post_id)
);


-- 5. TABLE FRIENDS

CREATE TABLE friends (
    friendship_id INT PRIMARY KEY AUTO_INCREMENT,

    user_id INT NOT NULL,
    friend_id INT NOT NULL,

    status VARCHAR(20)
    CHECK(status IN ('pending', 'accepted')),

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT chk_not_self_friend
    CHECK(user_id <> friend_id),

    CONSTRAINT fk_friends_user
    FOREIGN KEY (user_id)
    REFERENCES users(user_id),

    CONSTRAINT fk_friends_friend
    FOREIGN KEY (friend_id)
    REFERENCES users(user_id)
);


-- 6. TABLE POST LOGS

CREATE TABLE post_logs (
    log_id INT PRIMARY KEY AUTO_INCREMENT,
    post_id INT,
    post_content TEXT,
    deleted_at DATETIME DEFAULT CURRENT_TIMESTAMP
); 


INSERT INTO users(username, password, email)
VALUES
('alice', '123456', 'alice@gmail.com'),
('bob', '123456', 'bob@gmail.com'),
('charlie', '123456', 'charlie@gmail.com');


INSERT INTO posts(user_id, content)
VALUES
(1, 'Hello everyone'),
(2, 'Learning MySQL'),
(3, 'Social network project');


INSERT INTO comments(post_id, user_id, content)
VALUES
(1, 2, 'Nice post'),
(1, 3, 'Very good');


INSERT INTO likes(user_id, post_id)
VALUES
(1, 2),
(2, 1),
(3, 1);

INSERT INTO friends(user_id, friend_id, status)
VALUES
(1, 2, 'accepted'),
(1, 3, 'pending');

-- Chức năng 1: Khung nhìn Hồ sơ
CREATE VIEW view_user_info
AS SELECT 
	user_id, 
    username, 
    email, 
    created_at
FROM users;

SELECT * FROM view_user_info;

-- Chức năng 2: Đăng ký tài khoản
DELIMITER //
CREATE PROCEDURE sp_add_user (
	IN p_username VARCHAR(50),
    IN p_password VARCHAR(255),
    IN p_email VARCHAR(100)
)
BEGIN
	DECLARE count_email INT;
    DECLARE count_username INT;
    
    SELECT COUNT(*) INTO count_email
	FROM users
    WHERE email = p_email;
    
    SELECT COUNT(*) INTO count_username
	FROM users
    WHERE username = p_username;
    
    IF (count_username <> 0) THEN 
		SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Ten trung lap';
	ELSEIF (count_email <> 0) THEN
		SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Email trung lap';
	ELSE 	
		INSERT INTO users(username,password,email)
        VALUES(p_username, p_password, p_email);
	END IF;
END //
DELIMITER ;

-- Chức năng 3: Tự động đếm tương tác
-- like
DELIMITER //
CREATE TRIGGER tg_after_like_insert
AFTER INSERT ON likes
FOR EACH ROW
BEGIN
	UPDATE posts
    SET like_count = like_count + 1
    WHERE post_id = NEW.post_id;
END //
DELIMITER ;

INSERT INTO likes(user_id,post_id)
VALUES
    (3,3),
    (1,3);

DELIMITER //
CREATE TRIGGER tg_after_like_delete
AFTER DELETE ON likes
FOR EACH ROW
BEGIN
	UPDATE posts
    SET like_count = like_count - 1
    WHERE post_id = OLD.post_id AND like_count > 0;
END //
DELIMITER ;

DELETE FROM likes
WHERE user_id = 2 AND post_id = 1;

-- comment
DELIMITER //
CREATE TRIGGER tg_after_comment_insert
AFTER INSERT ON comments
FOR EACH ROW
BEGIN
	UPDATE posts
    SET comment_count = comment_count + 1
    WHERE post_id = NEW.post_id;
END //
DELIMITER ;

INSERT INTO comments(user_id,post_id,content)
VALUES
    (3,3,'zxcvbn'),
    (1,3,'qwertyuio');

DELIMITER //
CREATE TRIGGER tg_after_like_delete
AFTER DELETE ON comments
FOR EACH ROW
BEGIN
	UPDATE posts
    SET comment_count = comment_count - 1
    WHERE post_id = OLD.post_id AND comment_count > 0;
END //
DELIMITER ;

DELETE FROM comments
WHERE user_id = 2 AND post_id = 1;


-- Chức năng 4: Thống kê hoạt động
DELIMITER //
CREATE PROCEDURE sp_user_activity_report()
BEGIN
	SELECT u.user_id, username, COUNT(post_id) AS num_of_post,
		CASE
			WHEN SUM(like_count) IS NULL THEN  0
            ELSE SUM(like_count)
		END AS num_of_like
    FROM users u
    LEFT JOIN posts p 
    ON u.user_id = p.user_id
    GROUP BY user_id, username;
END //
DELIMITER ;

CALL sp_user_activity_report();


-- Chức năng 5: Xóa tài khoản toàn vẹn
DELIMITER //
CREATE PROCEDURE sp_delete_user (
	IN p_user_id INT
)
BEGIN
	DECLARE EXIT HANDLER FOR SQLEXCEPTION  
		BEGIN
			ROLLBACK;
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Lỗi hệ thống!!!';
		END;
        
    START TRANSACTION;    
        
	DELETE FROM likes
    WHERE user_id = p_user_id;
    
    DELETE FROM comments
    WHERE user_id = p_user_id;
    
    DELETE FROM friends
    WHERE user_id = p_user_id;
    
    DELETE FROM posts
    WHERE user_id = p_user_id;
    
	DELETE FROM users
    WHERE user_id = p_user_id;
    
    COMMIT;
END //
DELIMITER ;


-- Chức năng 6: Kiểm soát kết bạn 
DELIMITER //
CREATE TRIGGER tg_before_friend_insert
BEFORE INSERT ON friends
FOR EACH ROW
BEGIN
	DECLARE result_1 INT;
    DECLARE result_2 INT;
    
    SELECT friendship_id INTO result_1
    FROM friends
    WHERE user_id = NEW.user_id AND friend_id = NEW.friend_id;
    
    SELECT friendship_id INTO result_2
    FROM friends
    WHERE user_id = NEW.friend_id AND friend_id = NEW.user_id;
    
	IF(NEW.user_id  = NEW.friend_id) THEN
		SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'K the tu ket ban voi chinh minh';
	ELSEIF result_1 IS NOT NULL THEN
		SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Da tung gui loi ket ban voi nguoi nay roi';
	ELSEIF result_2 IS NOT NULL THEN
		SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Lời mời đảo chiều';
	END IF;
END //
DELIMITER ;