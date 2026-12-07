# QA Release Validation Sample — Payment Checkout Idempotency

[![Release Validation CI](https://github.com/sodharaj369/qa-release-validation-sample/actions/workflows/release-validation.yml/badge.svg)](https://github.com/sodharaj369/qa-release-validation-sample/actions/workflows/release-validation.yml)

> **Demo Notice:** This repository is a **public, synthetic QA work sample** created to demonstrate risk-based test planning, defect reporting, API + SQL reconciliation, and release-readiness decision-making. All endpoints, IDs, amounts, and database records are fictional.

---

## Quick Links for Reviewers

| Artifact | Purpose | Direct Link |
|---|---|---|
| **Release Readiness Summary** | One-page Go/No-Go recommendation & evidence | [RELEASE_READINESS_SUMMARY.md](./RELEASE_READINESS_SUMMARY.md) |
| **Risk-Based Test Plan** | Release scope, risk matrix, and deferred items | [docs/TEST_PLAN.md](./docs/TEST_PLAN.md) |
| **Bug Report (`BUG-PAY-1042`)** | Duplicate ledger entry on timeout + client retry | [docs/BUG_REPORT.md](./docs/BUG_REPORT.md) |
| **Test Cases (`TC-01` – `TC-08`)** | Functional, negative, reconciliation & regression cases | [docs/TEST_CASES.md](./docs/TEST_CASES.md) |
| **Postman Collection** | API requests & assertions for checkout/retry flow | [postman/checkout_idempotency.postman_collection.json](./postman/checkout_idempotency.postman_collection.json) |
| **SQL Fixture & Checks** | Schema, synthetic defect data & reconciliation queries | [sql/reconciliation_checks.sql](./sql/reconciliation_checks.sql) |

---

## Scenario Under Test

A fictional e-commerce/EdTech checkout service (**PayDemo**, release `v2.4.0-rc3`) processes a card payment via `POST /v1/payments/checkout`.

1. The customer submits a checkout request (`£45.00`, `ORD-90412`) with an `Idempotency-Key`.
2. The payment **succeeds on the server**, but a gateway/network hiccup causes the client to receive a **timeout** (`504 Gateway Timeout`).
3. The customer (or client SDK) **retries** the same request with the same `Idempotency-Key`.

### Single Business Outcome to Verify
Across UI, API, and SQL Server, the retry must converge on:
- **1** successful payment record (`CAPTURED`)
- **1** ledger debit entry (`£45.00`)
- **1** accurate customer-visible order status (`PAID`)

---

## Key Finding (Why This Matters)

While the API and UI returned `200 OK` (`CAPTURED`) on retry, **SQL reconciliation** ([sql/reconciliation_checks.sql](./sql/reconciliation_checks.sql)) revealed **2 ledger entries** for `ORD-90412` (`£90.00` total debited instead of `£45.00`). Based on this evidence, the release recommendation in [RELEASE_READINESS_SUMMARY.md](./RELEASE_READINESS_SUMMARY.md) is **NO-GO** until `BUG-PAY-1042` is resolved and re-verified.

---

## Run Automated Verification Locally

Requires Node.js 18+ (plus `sqlite3` CLI if available on PATH) and generates `reports/index.html`:

```bash
node scripts/run-validation.js
```

---

## Author

**Raj Sodha** — Senior QA Engineer (Web, Mobile, REST API & SQL Validation)  
Portfolio: [sodharaj369.github.io](https://sodharaj369.github.io/) · GitHub: [@sodharaj369](https://github.com/sodharaj369) · LinkedIn: [in/sodharaj369](https://www.linkedin.com/in/sodharaj369/)
