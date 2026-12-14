CREATE OR REPLACE FUNCTION get_total_revenue_by_month(p_year INT, p_month INT)
RETURNS NUMERIC
LANGUAGE sql STABLE
AS $$
    SELECT COALESCE(SUM(total_revenue), 0)
    FROM vw_monthly_revenue_summary
    WHERE year = p_year AND month = p_month;
$$;
