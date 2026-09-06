-- 初始化礼物数据
INSERT INTO gifts (gift_id, name, price, diamonds, icon, animation_url, type, is_active, sort_order, create_time, update_time) VALUES
('gift_heart', '爱心', 10, 1, '/icons/gift_heart.png', '/animations/heart.json', 'NORMAL', true, 1, NOW(), NOW()),
('gift_rose', '玫瑰', 50, 5, '/icons/gift_rose.png', '/animations/rose.json', 'NORMAL', true, 2, NOW(), NOW()),
('gift_car', '跑车', 500, 50, '/icons/gift_car.png', '/animations/car.json', 'PREMIUM', true, 3, NOW(), NOW()),
('gift_rocket', '火箭', 1000, 100, '/icons/gift_rocket.png', '/animations/rocket.json', 'SPECIAL', true, 4, NOW(), NOW()),
('gift_crown', '皇冠', 2000, 200, '/icons/gift_crown.png', '/animations/crown.json', 'PREMIUM', true, 5, NOW(), NOW()),
('gift_plane', '飞机', 5000, 500, '/icons/gift_plane.png', '/animations/plane.json', 'SPECIAL', true, 6, NOW(), NOW()),
('gift_island', '岛屿', 10000, 1000, '/icons/gift_island.png', '/animations/island.json', 'LIMITED', true, 7, NOW(), NOW());
