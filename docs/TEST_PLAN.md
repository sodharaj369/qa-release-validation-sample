# Risk-Based Test Plan — Payment Checkout Idempotency (`v2.4.0-rc3`)

> **Demo Notice:** Synthetic test plan created for portfolio demonstration.

## 1. Objective
Validate that `paydemo-checkout-service` (`v2.4.0-rc3`) handles gateway timeouts and client retries idempotently, guaranteeing **exactly one payment**, **one ledger debit**, and **one consistent customer-visible status** per order.

---

## 2. Risk-Based Prioritisation

| Risk Area | Likelihood | Impact | Priority | Testing Approach |
|---|---|---|---|---|
| Duplicate charge or duplicate ledger entry on timeout + retry | High | Critical (Financial) | **P0** | API retry simulation + SQL `payments` & `ledger_entries` count checks |
| Concurrent double-click / parallel retry race condition | Medium | Critical (Financial) | **P0** | Parallel `POST /v1/payments/checkout` requests with identical `Idempotency-Key` |
| Customer UI / receipt out of sync with DB after `504` | Medium | High (Support load) | **P1** | End-to-end UI status check + `GET /v1/orders/{id}` + SQL `orders` table |
| Idempotency key reused with tampered amount/payload | Low | High (Integrity) | **P1** | Negative API test expecting `422 Unprocessable Entity` |
| Card decline (`402`) followed by retry with new card | Medium | Medium | **P2** | Regression test ensuring new `Idempotency-Key` succeeds cleanly |

---

## 3. Scope: What We Test Now vs. What We Defer

### In Scope (Pre-Release Gate)
- `POST /v1/payments/checkout` with valid, missing, and reused `Idempotency-Key` headers.
- Simulated `504 Gateway Timeout` after server-side capture, followed by client retry.
- 3-layer reconciliation: **Customer UI → REST API → SQL Server (`orders`, `payments`, `ledger_entries`)**.
- Concurrent duplicate request handling.
- Regression on standard happy path and card-decline recovery.

### Deferred (Accepted for `v2.4.1`)
- **24-hour idempotency key TTL purge job:** Covered by existing nightly batch suite; low risk to live checkout.
- **Non-GBP multi-currency formatting:** Out of scope for UK GBP hotfix.
- **Load testing > 500 RPS:** Performance benchmarked separately in `v2.3.x`; no schema index changes in `v2.4.0-rc3` outside idempotency lookup.

---

## 4. Entry & Exit Criteria

- **Entry:** Build `v2.4.0-rc3` deployed to Staging with synthetic SQL seed data loaded (`sql/schema_and_seed.sql`).
- **Exit (GO):**
  - 100% of **P0** and **P1** test cases pass.
  - Zero open P0/P1 defects.
  - SQL reconciliation query returns `0` mismatched orders.
