# Bug Report — `BUG-PAY-1042`

> **Demo Notice:** Synthetic defect report created for portfolio demonstration.

| Field | Value |
|---|---|
| **ID** | `BUG-PAY-1042` |
| **Title** | Duplicate ledger debit created when client retries checkout after `504` gateway timeout |
| **Severity** | Critical (Financial Integrity) |
| **Priority** | P0 — Release Blocker |
| **Environment** | Staging (`v2.4.0-rc3`) · SQL Server 2022 |
| **Related Test Cases** | `TC-04` (Failed), `TC-05` (Failed) |

---

## Summary
When `POST /v1/payments/checkout` succeeds on the backend but the client receives a `504 Gateway Timeout` and retries with the same `Idempotency-Key`, the API returns `200 OK` (`CAPTURED`) and the UI displays `PAID` (`£45.00`). However, **the `ledger_entries` table records a second £45.00 debit**, resulting in `£90.00` debited in the ledger for a single `£45.00` order.

---

## Preconditions
- Order `ORD-90412` exists in `orders` with `status = 'PENDING'` and `amount_pence = 4500` (`£45.00`).
- Staging gateway fault-injection rule enabled to drop response after server capture (`simulate_timeout = true` for first attempt).

---

## Steps to Reproduce
1. Send `POST /v1/payments/checkout` with header `Idempotency-Key: idem-90412-a1` and body:
   ```json
   {
     "order_id": "ORD-90412",
     "amount_pence": 4500,
     "currency": "GBP",
     "payment_method_token": "tok_visa_demo_4242"
   }
   ```
2. Observe server captures payment (`PAY-77810`) and writes ledger row (`LDG-501`), while client receives `504 Gateway Timeout`.
3. Retry the exact same `POST /v1/payments/checkout` request with the same `Idempotency-Key: idem-90412-a1`.
4. Inspect the API response, customer order UI, and run `sql/reconciliation_checks.sql`.

---

## Actual Result
- **API Response:** `200 OK`, `status: "CAPTURED"`, `payment_id: "PAY-77810"` (looks normal).
- **Customer UI:** Order `ORD-90412` shows `PAID — £45.00` (looks normal).
- **SQL Server (`ledger_entries`):** **2 rows** exist for `ORD-90412` (`LDG-501` and `LDG-502`), totalling `9000` pence (`£90.00`).

---

## Expected Result
- API returns `200 OK` with the original `PAY-77810` payload.
- `payments` contains **1** row (`CAPTURED`).
- `ledger_entries` contains **1** debit row (`4500` pence).

---

## Root Cause Hypothesis
The idempotency check short-circuits `payments` insertion, but the ledger-posting handler executes outside the idempotency guard/transaction boundary on retry.

---

## Fix Verification Plan
Once patched in `v2.4.0-rc4`, re-run `TC-04` and `TC-05` via Postman and confirm `sql/reconciliation_checks.sql` returns `0` discrepancy rows.
