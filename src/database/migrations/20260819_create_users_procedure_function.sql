-- Procedure register dan sesi login/logout, plus function buat baca user dan sesi.

DROP PROCEDURE IF EXISTS register_user(VARCHAR, VARCHAR);

CREATE OR REPLACE PROCEDURE register_user(
    p_name VARCHAR,
    p_email VARCHAR,
    p_password VARCHAR,
    INOUT p_user_id INT
)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
BEGIN
    IF p_email IS NULL OR p_password IS NULL THEN
        RAISE EXCEPTION 'Required parameters must not be NULL';
    END IF;

    IF EXISTS (SELECT 1 FROM users WHERE users.email = p_email) THEN
        RAISE EXCEPTION 'Email already registered';
    END IF;

    INSERT INTO users (name, email, password, role)
    VALUES (
        COALESCE(NULLIF(TRIM(p_name), ''), split_part(p_email, '@', 1)),
        p_email,
        p_password,
        'customer'
    )
    RETURNING users.id INTO p_user_id;
END;
$$;

DROP FUNCTION IF EXISTS get_user_with_password_by_email(VARCHAR);

CREATE OR REPLACE FUNCTION get_user_with_password_by_email(
    p_email VARCHAR
)
RETURNS TABLE (id INT, name VARCHAR, email VARCHAR, password VARCHAR, role user_role, created_at TIMESTAMP, updated_at TIMESTAMP)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
BEGIN
    RETURN QUERY
        SELECT
            users.id,
            users.name,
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
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
BEGIN
    IF p_user_id IS NULL OR p_token IS NULL OR p_expires_at IS NULL THEN
        RAISE EXCEPTION 'Required session parameters must not be NULL';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM users WHERE users.id = p_user_id) THEN
        RAISE EXCEPTION 'User with ID % does not exist', p_user_id;
    END IF;

    -- Serialisasi login per user supaya dua login bersamaan tidak menyisakan dua sesi aktif.
    PERFORM pg_advisory_xact_lock(p_user_id);

    -- Satu sesi aktif per akun: login baru mencabut token sesi sebelumnya.
    UPDATE user_sessions
    SET
        is_active = FALSE,
        logout_at = NOW()
    WHERE user_sessions.user_id = p_user_id
      AND user_sessions.is_active = TRUE;

    INSERT INTO user_sessions (user_id, token, is_active, login_at, expires_at)
    VALUES (p_user_id, p_token, TRUE, NOW(), p_expires_at);
END;
$$;

CREATE OR REPLACE PROCEDURE logout_user_session(
    p_token VARCHAR
)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
BEGIN
    IF p_token IS NULL THEN
        RAISE EXCEPTION 'Token must not be NULL';
    END IF;

    UPDATE user_sessions
    SET
        is_active = FALSE,
        logout_at = NOW()
    WHERE token = p_token AND is_active = TRUE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Active session not found or already logged out';
    END IF;
END;
$$;

DROP FUNCTION IF EXISTS get_active_session_by_token(VARCHAR);

CREATE OR REPLACE FUNCTION get_active_session_by_token(
    p_token VARCHAR
)
RETURNS TABLE (
    id INT,
    user_id INT,
    name VARCHAR,
    email VARCHAR,
    role user_role,
    token VARCHAR,
    is_active BOOLEAN,
    login_at TIMESTAMP,
    logout_at TIMESTAMP,
    expires_at TIMESTAMP
)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
BEGIN
    RETURN QUERY
        SELECT
            user_sessions.id,
            user_sessions.user_id,
            users.name,
            users.email,
            users.role,
            user_sessions.token,
            user_sessions.is_active,
            user_sessions.login_at,
            user_sessions.logout_at,
            user_sessions.expires_at
        FROM user_sessions
        INNER JOIN users
            ON user_sessions.user_id = users.id
        WHERE user_sessions.token = p_token
          AND user_sessions.is_active = TRUE
          AND user_sessions.expires_at > NOW()
        LIMIT 1;
END;
$$;

CREATE OR REPLACE FUNCTION list_user_sessions()
RETURNS SETOF vw_user_sessions
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
    SELECT *
    FROM vw_user_sessions;
$$;
