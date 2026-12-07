-- Demo Notice: Synthetic SQL reconciliation checks used to validate release v2.4.0-rc3.
-- Purpose: Reconcile orders, payments, and ledger_entries to catch silent duplicate debits.

-- 1. Release Gate Reconciliation Query (must return 0 rows for GO)
SELECT
    o.order_id,
    o.status                                    AS customer_visible_status,
    o.amount_pence                              AS expected_amount_pence,
    COUNT(DISTINCT p.payment_id)                AS payment_count,
    COUNT(l.ledger_entry_id)                    AS ledger_entry_count,
    COALESCE(SUM(l.amount_pence), 0)            AS ledger_total_pence
FROM orders o
LEFT JOIN payments p
    ON p.order_id = o.order_id AND p.status = 'CAPTURED'
LEFT JOIN ledger_entries l
    ON l.order_id = o.order_id AND l.entry_type = 'DEBIT'
GROUP BY o.order_id, o.status, o.amount_pence
HAVING
    COUNT(DISTINCT p.payment_id) <> 1
    OR COUNT(l.ledger_entry_id) <> 1
    OR COALESCE(SUM(l.amount_pence), 0) <> o.amount_pence;

-- Expected output on synthetic seed data (surfaces BUG-PAY-1042):
-- order_id  | customer_visible_status | expected_amount_pence | payment_count | ledger_entry_count | ledger_total_pence
-- ORD-90412 | PAID                    | 4500                  | 1             | 2                  | 9000

-- 2. Spot-check single order audit trail
SELECT
    o.order_id,
    p.payment_id,
    p.idempotency_key,
    l.ledger_entry_id,
    l.amount_pence,
    l.created_at
FROM orders o
JOIN payments p ON p.order_id = o.order_id
JOIN ledger_entries l ON l.payment_id = p.payment_id
WHERE o.order_id = 'ORD-90412'
ORDER BY l.created_at;
