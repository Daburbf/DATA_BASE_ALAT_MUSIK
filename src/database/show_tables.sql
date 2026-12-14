SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
ORDER BY table_name;

SELECT id, name, email, role FROM users ORDER BY id;
SELECT * FROM alat_musik ORDER BY id;
SELECT * FROM orders ORDER BY id;
SELECT * FROM order_details ORDER BY id;
SELECT id, user_id, is_active, login_at, logout_at, expires_at
FROM user_sessions ORDER BY id;
