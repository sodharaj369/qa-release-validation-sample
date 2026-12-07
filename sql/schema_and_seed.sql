-- Demo Notice: Synthetic schema and seed data for QA portfolio demonstration.
-- Reproduces BUG-PAY-1042 (duplicate ledger entry on timeout + retry for ORD-90412).

CREATE TABLE orders (
    order_id      VARCHAR(20) PRIMARY KEY,
    customer_ref  VARCHAR(30) NOT NULL,
    amount_pence  INT         NOT NULL,
    currency      CHAR(3)     NOT NULL,
    status        VARCHAR(20) NOT NULL,
    updated_at    DATETIME2   NOT NULL
);

CREATE TABLE payments (
    payment_id       VARCHAR(20) PRIMARY KEY,
    order_id         VARCHAR(20) NOT NULL REFERENCES orders(order_id),
    idempotency_key  VARCHAR(64) NOT NULL,
    amount_pence     INT         NOT NULL,
    status           VARCHAR(20) NOT NULL,
    created_at       DATETIME2   NOT NULL
);

CREATE TABLE ledger_entries (
    ledger_entry_id  VARCHAR(20) PRIMARY KEY,
    order_id         VARCHAR(20) NOT NULL REFERENCES orders(order_id),
    payment_id       VARCHAR(20) NOT NULL REFERENCES payments(payment_id),
    entry_type       VARCHAR(16) NOT NULL,
    amount_pence     INT         NOT NULL,
    created_at       DATETIME2   NOT NULL
);

-- Synthetic seed data
INSERT INTO orders (order_id, customer_ref, amount_pence, currency, status, updated_at) VALUES
('ORD-90411', 'CUST-1001', 3000, 'GBP', 'PAID', '2026-12-01T10:00:02Z'),
('ORD-90412', 'CUST-1002', 4500, 'GBP', 'PAID', '2026-12-01T10:15:09Z');

INSERT INTO payments (payment_id, order_id, idempotency_key, amount_pence, status, created_at) VALUES
('PAY-77809', 'ORD-90411', 'idem-90411-01', 3000, 'CAPTURED', '2026-12-01T10:00:02Z'),
('PAY-77810', 'ORD-90412', 'idem-90412-a1', 4500, 'CAPTURED', '2026-12-01T10:15:01Z');

-- ORD-90411: clean 1:1 ledger entry
-- ORD-90412: BUG-PAY-1042 -> retry after 504 created a second ledger debit (LDG-502)
INSERT INTO ledger_entries (ledger_entry_id, order_id, payment_id, entry_type, amount_pence, created_at) VALUES
('LDG-500', 'ORD-90411', 'PAY-77809', 'DEBIT', 3000, '2026-12-01T10:00:02Z'),
('LDG-501', 'ORD-90412', 'PAY-77810', 'DEBIT', 4500, '2026-12-01T10:15:01Z'),
('LDG-502', 'ORD-90412', 'PAY-77810', 'DEBIT', 4500, '2026-12-01T10:15:09Z');
