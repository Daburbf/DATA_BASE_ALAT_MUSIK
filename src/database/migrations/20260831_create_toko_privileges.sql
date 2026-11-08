DO $$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE pg_roles.rolname = 'toko_admin') THEN
        CREATE ROLE toko_admin;
    END IF;

    IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE pg_roles.rolname = 'toko_user') THEN
        CREATE ROLE toko_user;
    END IF;
END;
$$;
