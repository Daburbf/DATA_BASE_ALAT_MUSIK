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

CREATE OR REPLACE PROCEDURE create_user_session(
    p_user_id INT,
    p_token VARCHAR,
    p_expires_at TIMESTAMP
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_user_id IS NULL OR p_token IS NULL OR p_expires_at IS NULL THEN
        ROLLBACK;
        RAISE EXCEPTION 'Required session parameters must not be NULL';
    END IF;

    INSERT INTO user_sessions (user_id, token, is_active, login_at, expires_at)
    VALUES (p_user_id, p_token, TRUE, NOW(), p_expires_at);

    COMMIT;
END;
$$;

CREATE OR REPLACE PROCEDURE logout_user_session(
    p_token VARCHAR
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_token IS NULL THEN
        ROLLBACK;
        RAISE EXCEPTION 'Token must not be NULL';
    END IF;

    UPDATE user_sessions
    SET
        is_active = FALSE,
        logout_at = NOW()
    WHERE token = p_token AND is_active = TRUE;

    IF NOT FOUND THEN
        ROLLBACK;
        RAISE EXCEPTION 'Active session not found or already logged out';
    END IF;

    COMMIT;
END;
$$;

CREATE OR REPLACE FUNCTION get_active_session_by_token(
    p_token VARCHAR
)
RETURNS TABLE (
    id INT,
    user_id INT,
    token VARCHAR,
    is_active BOOLEAN,
    login_at TIMESTAMP,
    logout_at TIMESTAMP,
    expires_at TIMESTAMP
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
        SELECT
            user_sessions.id,
            user_sessions.user_id,
            user_sessions.token,
            user_sessions.is_active,
            user_sessions.login_at,
            user_sessions.logout_at,
            user_sessions.expires_at
        FROM user_sessions
        WHERE user_sessions.token = p_token
          AND user_sessions.is_active = TRUE
          AND user_sessions.expires_at > NOW()
        LIMIT 1;
END;
$$;
