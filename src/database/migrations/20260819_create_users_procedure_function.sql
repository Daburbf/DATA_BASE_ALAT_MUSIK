CREATE OR REPLACE PROCEDURE register_user(
    p_email VARCHAR,
    p_password VARCHAR
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_email IS NULL OR p_password IS NULL THEN
        ROLLBACK;
        RAISE EXCEPTION 'Required parameters must not be NULL';
    END IF;

    INSERT INTO users (name, email, password, role)
    VALUES (split_part(p_email, '@', 1), p_email, p_password, 'customer');

    COMMIT;
END;
$$;

CREATE OR REPLACE FUNCTION get_user_with_password_by_email(
    p_email VARCHAR
)
RETURNS TABLE (id INT, email VARCHAR, password VARCHAR, role user_role, created_at TIMESTAMP, updated_at TIMESTAMP)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
        SELECT
            users.id,
            users.email,
            users.password,
            users.role,
            users.created_at,
            users.updated_at
        FROM users
        WHERE users.email = p_email
        LIMIT 1;
END;
$$;
