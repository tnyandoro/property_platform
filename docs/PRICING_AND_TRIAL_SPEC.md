# PropaKeep pricing and trial specification

## Launch pricing

All public launch prices are in USD.

| Plan | Monthly | Annual (10 months) | Active units |
| --- | ---: | ---: | ---: |
| Starter | $5 | $50 | Up to 5 |
| Growth | $15 | $150 | Up to 30 |
| Professional | $35 | $350 | Up to 100 |
| Enterprise | Custom | Custom | 100+ |

Annual billing is paid upfront and represents two months free compared with twelve monthly payments.

## Plan entitlements

- Starter: property, unit and tenant records; lease records and document storage; rent and payment tracking; maintenance requests; tenant portal; portfolio dashboard.
- Growth: Starter features plus inspections and photo evidence, lease renewal and extension workflows, tenant notifications, document publishing and sharing, detailed operational reports, and up to five staff accounts.
- Professional: Growth features plus multiple staff accounts, role-based access, portfolio-wide reporting, advanced operational oversight, priority support and data export.
- Enterprise: Professional features plus custom onboarding and migration, dedicated support, custom integrations and tailored access/reporting.

Tenant portal access is included. Tenants do not purchase a separate PropaKeep subscription.

## Trial policy

- Trial duration: 45 days.
- Trial access: full feature access for the selected plan.
- Payment card: not required to start.
- Conversion: no automatic charge at trial expiry; the organisation must actively choose and pay for a subscription.
- Notifications: send reminders on trial days 30, 38, 42 and 45.
- Expiry: retain customer data during a documented grace period; do not silently delete portfolio data.
- Trial start and expiry timestamps must be stored server-side and calculated using UTC.

## Subscription implementation requirements

The pricing UI is informational until the subscription lifecycle is implemented. Before enabling trial registration or paid checkout, implement server-side plan entitlements, organisation-level subscription records, active-unit counting, trial lifecycle enforcement, payment records, idempotent provider webhook handling, and access rules for expired subscriptions.

The Linkwa integration must not activate or renew a subscription based solely on the browser redirect. Only a verified provider event or server-side status confirmation can mark a payment successful.

## Initial presentation

- Public pricing page: /pricing.
- Homepage pricing preview: follow-up frontend task.
- Registration and plan selection: follow-up onboarding task.
- In-app Billing & Subscription area: follow-up account-management task.
