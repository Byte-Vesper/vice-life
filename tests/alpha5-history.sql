
SELECT id AS anchor, 0 AS boundary, 0 AS track, 0 AS desk, id, payload FROM recovery_slips WHERE id > ?
UNION ALL
SELECT anchor, id AS boundary, 0 AS track, 1 AS desk, id, payload FROM dispatch_slips WHERE id > ?
UNION ALL
SELECT anchor, after_desk AS boundary, id AS track, 2 AS desk, id, payload FROM pursuit_slips WHERE id > ?
UNION ALL
SELECT anchor, after_desk AS boundary, after_trail AS track, 3 AS desk, id, payload FROM valet_slips WHERE id > ?
ORDER BY anchor, boundary, track, desk, id LIMIT 32