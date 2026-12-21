SELECT id AS anchor, 0 AS boundary, 0 AS desk, id, payload FROM recovery_slips WHERE id > ?
UNION ALL
SELECT anchor, id AS boundary, 1 AS desk, id, payload FROM dispatch_slips WHERE id > ?
UNION ALL
SELECT anchor, after_desk AS boundary, 2 AS desk, id, payload FROM pursuit_slips WHERE id > ?
ORDER BY anchor, boundary, desk, id LIMIT 32
