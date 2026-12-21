SELECT id AS anchor, 0 AS desk, id, payload FROM recovery_slips WHERE id > ?
UNION ALL
SELECT anchor, 1 AS desk, id, payload FROM dispatch_slips WHERE id > ?
ORDER BY anchor, desk, id LIMIT 32
