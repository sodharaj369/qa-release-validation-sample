# Release Readiness Summary — PayDemo Checkout `v2.4.0-rc3`

> **Demo Notice:** Synthetic QA work sample using fictional data for portfolio review.

| Field | Detail |
|---|---|
| **Release / Build** | `paydemo-checkout-service` `v2.4.0-rc3` |
| **Scope** | Payment checkout timeout recovery & idempotent retry handling |
| **QA Owner** | Raj Sodha (Senior QA Engineer) |
| **Environment** | Staging (`https://staging-api.paydemo.example`) · SQL Server 2022 (synthetic fixture) |
| **Recommendation** | **NO-GO — Hold Release** (1 Open P0 Financial Integrity Defect: `BUG-PAY-1042`) |

---

## 1. Executive Summary

Release `v2.4.0-rc3` introduces client retry support after `504` checkout timeouts. Six of eight planned checks passed, confirming standard checkout, header validation, payload-mismatch rejection, and decline recovery.

However, **SQL Server reconciliation caught a silent P0 defect (`BUG-PAY-1042`)**: when a first checkout request succeeds on the server, times out before reaching the client, and is retried with the same `Idempotency-Key`, the API returns `200 OK` (`CAPTURED`) and the UI shows `PAID`, **but the ledger table records a second £45.00 debit**.

**Decision:** **Do not ship to production** until ledger insertion is guarded by the same atomic idempotency transaction as payment capture.

---

## 2. Test Execution Summary

| ID | Test Area | Result | Evidence / Notes |
|---|---|---|---|
| `TC-01` | Standard checkout happy path | **PASS** | 1 payment, 1 ledger row, UI = `PAID` |
| `TC-02` | Missing `Idempotency-Key` header | **PASS** | `400 Bad Request` returned as expected |
| `TC-03` | Retry after `504` timeout (API response) | **PASS** | API returns `200 OK` with original `payment_id` |
| `TC-04` | **Timeout + retry SQL ledger reconciliation** | **FAIL** | **2 ledger rows (`£90.00`) for 1 order (`BUG-PAY-1042`)** |
| `TC-05` | Concurrent double-submit (same key) | **FAIL** | Same root cause as `BUG-PAY-1042` (race on ledger insert) |
| `TC-06` | Same `Idempotency-Key` with altered amount | **PASS** | `422 Unprocessable Entity` (`IDEMPOTENCY_CONFLICT`) |
| `TC-07` | Customer order status & receipt sync | **PASS** | Receipt shows single `£45.00` charge (masks DB duplicate) |
| `TC-08` | Card decline (`402`) followed by new-key retry | **PASS** | Clean recovery with 1 payment & 1 ledger row |

**Totals:** `6 Passed` · `2 Failed` (both tied to `BUG-PAY-1042`) · `0 Blocked`

---

## 3. UI vs. API vs. SQL Reconciliation Evidence (`ORD-90412`)

| Layer | Observed State After Retry | Expected State | Status |
|---|---|---|---|
| **Customer UI** | Order `ORD-90412`: `PAID` (`£45.00`) | `PAID` (`£45.00`) | Matches |
| **REST API (`GET /v1/orders/ORD-90412`)** | `status: "CAPTURED"`, `amount: 4500` | `CAPTURED`, `4500` | Matches |
| **SQL `payments` table** | `1` row (`PAY-77810`, `CAPTURED`) | `1` row | Matches |
| **SQL `ledger_entries` table** | **`2` rows (`LDG-501`, `LDG-502` = `£90.00`)** | **`1` row (`£45.00`)** | **MISMATCH** |

> See [sql/reconciliation_checks.sql](./sql/reconciliation_checks.sql) for the exact query that surfaced this discrepancy.

---

## 4. Open Risks & Deferred Items

- **Blocker (Must Fix Before Release):**
  - `BUG-PAY-1042` — Duplicate ledger entry on timeout + retry ([docs/BUG_REPORT.md](./docs/BUG_REPORT.md)).
- **Deferred (Low Risk, Accepted for `v2.4.1`):**
  - Idempotency key TTL expiry cleanup job (> 24h) — covered by existing nightly batch tests.
  - Multi-currency rounding display for non-GBP test cards — out of scope for UK GBP checkout hotfix.

---

## 5. Sign-Off & Next Steps

- **Current Status:** **NO-GO**
- **Required to Unblock:**
  1. Wrap payment capture and `ledger_entries` insert in a single atomic transaction with a unique constraint on `(order_id, idempotency_key, entry_type)`.
  2. Deploy fix to Staging (`v2.4.0-rc4`).
  3. Re-run `TC-04`, `TC-05`, and full regression suite (`TC-01`–`TC-08`) + SQL reconciliation checks before issuing **GO**.
