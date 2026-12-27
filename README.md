# PropaKeep

PropaKeep is a property lifecycle and operations platform for property managers, landlords and tenants. It brings property records, inspections, leasing, maintenance workflows and tenant communication into one application.

## Application architecture

- **Backend:** Ruby on Rails 8.1 JSON API.
- **Frontend:** React, TypeScript and Vite (in `frontend/`).
- **Database:** PostgreSQL, hosted on Supabase in the deployed environment.
- **Web server / hosting:** Puma in a Docker image, deployed to Render.
- **Frontend hosting:** Vercel.
- **File storage:** Active Storage backed by Cloudinary in production; local disk in development and test.
- **Background jobs:** Solid Queue, using PostgreSQL for durable job storage.
- **Transactional email:** Resend's HTTPS API in production.

The API is versioned under `/api/v1`. The `/up` endpoint is the Rails health check.

## Main capabilities

- Organisation-based workspaces and property assignments.
- Property, building, unit, room and ownership records.
- Property inspections, inspection snapshots, amendments and photo evidence.
- Lease management, tenant invitations and account activation.
- Tenant portal for leases, property documents, photos, notifications and maintenance requests.
- Maintenance workflow covering assignment, approval, scheduling, completion, verification, costs and supporting documents.
- Tenant lease-extension requests and manager-issued renewal proposals.
- Password reset using expiring, single-use tokens.
- Audit-log records for models that include the `Auditable` concern.
- Tenant notification email delivery with delivery-state tracking, retry handling and Resend idempotency keys.

## Repository layout

```text
app/                 Rails models, controllers, jobs, mailers and policies
config/              Rails, database, storage, queue and deployment configuration
db/                  Migrations, schema and seeds
frontend/            React + TypeScript application
test/                Rails automated tests
.github/workflows/   CI workflows
Dockerfile           Production container build
```

## Local development

Requirements:

- Ruby compatible with the version in `.ruby-version` (the production image currently uses Ruby 3.3.1).
- Bundler.
- Node.js and npm.
- PostgreSQL, or a development database URL you can access.

Install backend dependencies and prepare the development database:

```sh
bundle install
bin/rails db:prepare
bin/rails server
```

In a second terminal, install and run the frontend:

```sh
cd frontend
npm install
npm run dev
```

The Vite development server runs on its default local port. In development, the frontend API client defaults to `http://localhost:3000`.

### Environment configuration

Keep secrets in environment variables or a local `.env` file. Never commit credentials.

The backend uses these settings where applicable:

| Variable | Purpose |
| --- | --- |
| `DATABASE_URL` | PostgreSQL connection URL when using an externally configured database. |
| `RAILS_MASTER_KEY` | Decrypts Rails credentials when required. |
| `FRONTEND_URL` | PropaKeep Property Management frontend origin used in email links and CORS configuration. |\n| `VENDOR_FRONTEND_URL` | Independently deployed Vendor Network frontend origin allowed by the API CORS policy. |
| `MAILER_FROM` | Sender address for application email. |
| `RESEND_API_KEY` | Resend API key; required to send production email. |
| `CLOUDINARY_CLOUD_NAME` | Cloudinary account name for production file storage. |
| `CLOUDINARY_API_KEY` | Cloudinary API key. |
| `CLOUDINARY_API_SECRET` | Cloudinary API secret. |
| `RAILS_MAX_THREADS` | Rails database connection pool size. |
| `JOB_THREADS` | Solid Queue worker threads (default: `3`). |
| `JOB_PROCESSES` | Solid Queue worker processes (default: `1`). |
| `SOLID_QUEUE_IN_PUMA` | Enables the Solid Queue supervisor in the Puma process when set to `true`. |
| `GEOCODING_PROVIDER` | Geocoding adapter to use (currently `google`). |
| `GOOGLE_MAPS_API_KEY` | Google Maps Geocoding API key; when absent, service-area geocoding remains disabled. |

For local development, email delivery uses Action Mailer's file delivery and does not send messages through Resend. Use a local `FRONTEND_URL` such as `http://localhost:5173`. Vendor service-area geocoding runs asynchronously through Solid Queue; configure `GEOCODING_PROVIDER=google` and `GOOGLE_MAPS_API_KEY` to enable it. The geocoding service is provider-independent, so additional adapters can be added without changing marketplace models or jobs.

## Tests and quality checks

The Rails test runner is `script/test`. It always selects the dedicated local PostgreSQL database `property_platform_test`, overrides any inherited `DATABASE_URL`, checks that `qpdf` is installed, and skips local SimpleCov report generation so tracked coverage reports are not modified. It does not create, migrate, reset or prepare a database.

On Ubuntu/WSL, install the required local system packages if they are not already present:

```sh
sudo apt install postgresql qpdf libvips42t64
```

Create and migrate the dedicated test database once (or after pulling new migrations). This command explicitly targets the local test database; do not remove the environment variables:

```sh
RAILS_ENV=test DATABASE_URL="postgresql:///property_platform_test?host=/var/run/postgresql" bundle exec rails db:create db:migrate
```

Run the complete Rails suite:

```sh
bash script/test
```

Run an individual test file or test line by passing the usual Rails test arguments:

```sh
bash script/test test/services/safe_pdf_upload_test.rb
bash script/test test/requests/tenant_maintenance_requests_test.rb:332
```

Run the frontend tests and production build:

```sh
cd frontend
npm test
npm run build
```

The repository CI workflow also runs the configured Ruby linting and security checks. Check the GitHub Actions result for the commit or pull request before merging.

## Production deployment

The deployed architecture uses independently hosted frontends and a shared modular Rails API:

1. The Rails API is built from the repository's `Dockerfile` and deployed to Render.
2. The PropaKeep Property Management React frontend is built from `frontend/` and deployed to Vercel.\n3. The Vendor Network React frontend is built from `vendor-frontend/` and deployed as a separate Vercel project.

Configure the production environment on the Rails service with the database URL, Rails secrets, Cloudinary credentials, frontend origin and email settings. `FRONTEND_URL` must be an HTTPS URL with a valid host in production. Configure and verify the sender domain in Resend before enabling production email delivery.

The production Rails environment uses Cloudinary for Active Storage and Resend's HTTPS API for email. If `RESEND_API_KEY` is absent, Action Mailer delivery is disabled rather than silently falling back to SMTP.

### Background jobs on Render

Production uses Solid Queue. For the current single-service Render setup, set:

```text
SOLID_QUEUE_IN_PUMA=true
```

on the Rails web service and redeploy. This starts the Solid Queue supervisor alongside Puma. Without a running worker, jobs can remain persisted in PostgreSQL without being processed.

For higher job volume, a separate Render Background Worker can use the same repository and Docker image with this start command:

```sh
bundle exec ruby bin/jobs start
```

Give that worker the same database connection and required Rails secrets and email configuration. If a separate worker is used, disable `SOLID_QUEUE_IN_PUMA` on the web service to avoid running both worker arrangements unnecessarily.

The configured recurring maintenance scheduler runs `GenerateDueMaintenanceSchedulesJob` daily at 01:00 UTC.

## Data isolation and auditability

Organisation ownership is represented by `organization_id` and the `TenantScoped` model concern. Controllers and service queries must explicitly scope records to the current organisation and, for tenant-facing endpoints, to the authenticated tenant's verified profile and eligible lease. Do not rely on an unscoped lookup followed only by a UI check.

The `Auditable` concern writes create, update and destroy events to `AuditLog` after commit. Include it on models whose changes should be recorded, and ensure the current actor is set through the application's request context.

## Security and operational notes

- Never commit `.env`, API keys, database credentials or `config/master.key`.
- Keep tenant document and photo downloads behind authenticated, ownership-scoped API endpoints.
- Tenant access must be checked against organisation, tenant identity, lease and source record as appropriate.
- Uploaded files are subject to server-side type, size and processing limits; do not rely only on browser validation.
- Password reset and invitation links use expiring, single-use tokens. Do not log or persist their raw token values.
- Review CI and deployment health after changes to the Rails API, frontend or background-job configuration.
