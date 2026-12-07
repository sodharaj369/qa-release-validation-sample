# Test Cases — Payment Checkout & Retry (`TC-01` to `TC-08`)

> **Demo Notice:** Synthetic test cases created for portfolio demonstration.

| ID | Title | Type | Priority | Status |
|---|---|---|---|---|
| `TC-01` | Standard checkout happy path | Functional | P0 | **PASS** |
| `TC-02` | Reject checkout without `Idempotency-Key` | Negative | P1 | **PASS** |
| `TC-03` | Retry after `504` timeout returns original `CAPTURED` API response | Functional | P0 | **PASS** |
| `TC-04` | SQL reconciliation after timeout + retry (1 payment, 1 ledger row) | Data / SQL | P0 | **FAIL (`BUG-PAY-1042`)** |
| `TC-05` | Concurrent double-submit with identical `Idempotency-Key` | Concurrency | P0 | **FAIL (`BUG-PAY-1042`)** |
| `TC-06` | Retry with same `Idempotency-Key` but modified amount | Negative | P1 | **PASS** |
| `TC-07` | Customer order status & receipt UI matches persisted `payments` state | E2E / UI | P1 | **PASS** |
| `TC-08` | Card decline (`402`) followed by retry with new card & new key | Regression | P2 | **PASS** |

---

## Detailed Steps

### `TC-01` — Standard checkout happy path
- **Steps:** Send `POST /v1/payments/checkout` for `ORD-90411` (`£30.00`) with unique `Idempotency-Key: idem-90411-01`.
- **Expected:** `200 OK` (`CAPTURED`); `1` row in `payments`; `1` row in `ledger_entries` (`3000` pence); UI shows `PAID`.
- **Actual:** Matched expected across API, UI, and SQL. (**PASS**)

### `TC-02` — Reject checkout without `Idempotency-Key`
- **Steps:** Send `POST /v1/payments/checkout` omitting the `Idempotency-Key` header.
- **Expected:** `400 Bad Request` (`MISSING_IDEMPOTENCY_KEY`); `0` rows written to `payments` or `ledger_entries`.
- **Actual:** `400 Bad Request` returned; no DB writes. (**PASS**)

### `TC-03` — Retry after `504` timeout returns original `CAPTURED` API response
- **Steps:** Trigger checkout for `ORD-90412` (`idem-90412-a1`) with simulated `504` timeout, then retry with the same `Idempotency-Key`.
- **Expected:** Retry returns `200 OK` with `status: "CAPTURED"` and `idempotent_replay: true`.
- **Actual:** Returned `200 OK` (`PAY-77810`). (**PASS**)

### `TC-04` — SQL reconciliation after timeout + retry
- **Steps:** After `TC-03`, execute `sql/reconciliation_checks.sql` for `ORD-90412`.
- **Expected:** `payment_count = 1`, `ledger_count = 1`, `ledger_total_pence = 4500`.
- **Actual:** `payment_count = 1`, **`ledger_count = 2` (`LDG-501`, `LDG-502`), `ledger_total_pence = 9000`**. (**FAIL — `BUG-PAY-1042`**)

### `TC-05` — Concurrent double-submit with identical `Idempotency-Key`
- **Steps:** Fire 2 parallel `POST /v1/payments/checkout` requests for `ORD-90413` with `idem-90413-race`.
- **Expected:** Both return `200 OK` (or one `200` + one `409` in-flight) and SQL shows `1` payment and `1` ledger row.
- **Actual:** Both requests returned `200 OK`, and `ledger_entries` recorded `2` debit rows. (**FAIL — `BUG-PAY-1042`**)

### `TC-06` — Retry with same `Idempotency-Key` but modified amount
- **Steps:** Reuse `idem-90411-01` from `TC-01` with `amount_pence: 9900` instead of `3000`.
- **Expected:** `422 Unprocessable Entity` (`IDEMPOTENCY_CONFLICT`); no new payment or ledger row.
- **Actual:** `422 Unprocessable Entity` returned; DB unchanged. (**PASS**)

### `TC-07` — Customer order status & receipt UI matches persisted `payments` state
- **Steps:** Open `/orders/ORD-90412` in browser after `TC-03` retry recovery and compare with `GET /v1/orders/ORD-90412`.
- **Expected:** UI displays `PAID`, `£45.00`, and single receipt reference `PAY-77810`.
- **Actual:** UI and API match (`PAID`, `£45.00`). (**PASS** — note: UI does not surface the backend ledger duplicate)

### `TC-08` — Card decline (`402`) followed by retry with new card & new key (Regression)
- **Steps:** Submit `ORD-90414` with `tok_visa_decline` (`idem-90414-01`), then retry with `tok_visa_demo_4242` and new key `idem-90414-02`.
- **Expected:** First call returns `402 Payment Required` (`0` ledger rows); second call returns `200 OK` (`1` payment, `1` ledger row).
- **Actual:** Matched expected. (**PASS**)
