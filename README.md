# Property lifecycle platform — schema notes

Four migrations, in build order:

1. `001_foundation.rb` — organizations (tenant boundary), users, parties, property_assignments
2. `002_property_registry.rb` — properties, ownership history, buildings, units, rooms, items
3. `003_inspection_engine.rb` — inspections, immutable inspection_items, amendments, photos
4. `004_leasing_and_maintenance.rb` — leases, maintenance, damage assessments, documents, audit_logs

## Key decisions baked into this schema

- **Organization is the tenant root.** Every table carries `organization_id`. Enforce this at the query layer with a gem like `acts_as_tenant` or Postgres row-level security — don't rely on controllers remembering to scope.
- **No `owner_id` column on `properties`.** Current owner is derived: `PropertyOwnership.where(property_id: x, end_date: nil)`. Add a cached column later only if profiling shows you need it — never treat it as the source of truth.
- **Bedrooms/bathrooms live on `units`, not `properties`.** Properties get denormalized rollups (`cached_total_units`, `cached_total_bedrooms`) refreshed via an `after_commit` callback on `units`, for dashboard/search speed.
- **Inspections are append-only snapshots.** `inspection_items` rows are never updated once `inspections.locked_at` is set. Corrections go into `inspection_amendments`. This makes move-in vs move-out comparison a plain join on `property_item_id` across two inspections, not a diff against mutable state.
- **`condition` is both an enum and a `condition_score` integer (1–5).** The label is for humans; the score is what you sort, average, and diff on.
- **Photos attach via two nullable FKs, not a polymorphic association**, so foreign key constraints stay real. A check constraint enforces at least one is set.
- **`property_assignments` gives object-level authorization** (which agent can touch which property), which a flat `role` enum on `users` can't express. Pair this with Pundit/CanCanCan policies scoped by `organization_id + property_assignments`.

## Suggested next steps

- Add `acts_as_tenant`-style default scoping before writing any controllers.
- Wire `audit_logs` writes via a model concern (e.g. `Auditable`) triggered in `after_save`/`after_destroy`, not manually in each controller action.
- Photo uploads: use `has_one_attached`/`has_many_attached` with Active Storage pointed at S3, or issue presigned URLs directly from an API endpoint if you want true direct-to-S3 upload from the mobile inspection flow.


## Tenant invitations and account activation

Management users with the `invite_tenants` property capability (or organisation administrators) can invite a tenant from an active lease. Estate360 emails a single-use activation link. The raw token is never stored; only its SHA-256 digest is persisted. The link expires after seven days. The tenant sets their name and password on the activation page, after which they can sign in using the Tenant workspace.
Management users with the relevant property capability can also list invitations for a property, resend a pending invitation, or revoke it. Resending rotates the token and invalidates the previous link; revocation immediately prevents activation. Expired invitations are marked expired when accessed and can be replaced with a new invitation.


### Local email testing

Development uses Action Mailer's file delivery. Generated messages are written to `tmp/mails`; no external email is sent.

```sh
MAILER_FROM='Estate360 <estate360@saraphim.co.za>'
FRONTEND_URL='http://localhost:5173'
```

The default sender is `estate360@saraphim.co.za`. Override it with `MAILER_FROM` when required.

### Production email (Resend API)

Production email delivery is enabled only when `RESEND_API_KEY` is configured on the Rails service. Before enabling it, verify `saraphim.co.za` in Resend and publish the DNS records Resend supplies.

Set these environment variables on the Rails service:

- `RESEND_API_KEY`: Resend API key (keep this secret; never commit it).
- `MAILER_FROM`: `Estate360 <estate360@saraphim.co.za>`.
- `FRONTEND_URL`: public frontend origin, for example `https://property-platform.vercel.app`. This is used in activation and password-reset links, validated as HTTPS in production, and allowed for cross-origin API requests.

The production Rails configuration uses Resend's HTTPS API delivery method; it does not use SMTP host, port, or username settings. `FRONTEND_HOST` is not used. Do not enable production delivery until the sender domain is verified.

### Production image uploads

The Rails service stores uploaded images in Cloudinary. Configure `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, and `CLOUDINARY_API_SECRET` in the Rails hosting environment; never commit these values. Set `FRONTEND_URL` to the deployed frontend origin so browser uploads from that origin pass CORS checks.

### Background jobs (Solid Queue)

Production Active Job jobs are persisted by Solid Queue in the primary PostgreSQL database. The web service applies migrations during startup.

For the current single-service Render deployment, start with the existing Puma integration by setting `SOLID_QUEUE_IN_PUMA=true` on the Rails web service. This runs the Solid Queue supervisor alongside Puma without requiring another paid service. Keep the service running continuously; queued jobs remain in PostgreSQL during restarts and resume when the process returns.

When job volume justifies separate capacity, create a Render Background Worker from the same repository and Dockerfile, using `bundle exec ruby bin/jobs start` as its start command. Give it the same database and Rails secrets as the web service, plus the email settings required by mail jobs (`RESEND_API_KEY`, `MAILER_FROM`, and `FRONTEND_URL`). After the dedicated worker is running, unset `SOLID_QUEUE_IN_PUMA` on the web service so the queue is not needlessly processed by both configurations.

Optional capacity settings: `JOB_THREADS` (default `3`) and `JOB_PROCESSES` (default `1`). The recurring maintenance scheduler runs `GenerateDueMaintenanceSchedulesJob` daily at 01:00 UTC.
