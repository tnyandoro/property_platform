# PropaKeep Vendor Network — Architecture Baseline

**Status:** Initial engineering baseline  
**Launch markets:** South Africa (ZA) and Zimbabwe (ZW)  
**Backend:** Existing PropaKeep Rails 8.1 API, modular domain boundary  
**Frontend:** Separate Vendor Network web application (planned)  
**Property integration:** Versioned, authenticated API (planned)

## 1. Product boundary

PropaKeep Vendor Network is a multi-sided services marketplace. It supports:
- Vendor businesses that register once and can serve many customers and property organisations.
- Individual customers who discover and engage vendors through public marketplace features.
- Property organisations that maintain private vendor relationships, invitations, approvals and agreed terms.
- A future PropaKeep Property integration that creates and tracks maintenance work without making the marketplace dependent on the property-management product.

The marketplace and property-management application are separate product experiences. Initially they share the existing Rails deployment, database and authentication foundation. Vendor Network code must remain modular and extractable.

## 2. Core domain distinction

Do not model a vendor business as a property-management `Organization`.

The existing `Organization` is the tenant boundary for property-management records. A vendor business is a separate marketplace entity and may have relationships with many property organisations.

Initial domain concepts:

- `VendorBusiness`: vendor's public/business identity, business type (individual or company), display name, legal name where applicable, registration details, public contact channels, verification state and account status.
- `VendorMembership`: association between an existing authenticated `User` and a vendor business, with roles such as owner, administrator and staff.
- `VendorService`: services offered by a vendor business, linked to centrally managed service categories.
- `ServiceCategory`: hierarchical, administrable category directory; vendors may offer multiple categories.
- `VendorServiceArea`: geographic coverage for a vendor, expressed with country and administrative/locality identifiers plus optional coordinates/radius where supported.
- `VendorOrganisationRelationship`: relationship between a vendor business and an existing property-management `Organization`; stores that organisation's invitation, approval/suspension state, preferred status, private notes and agreed terms. Enforce uniqueness per vendor business and property organisation.
- `VendorVerification` and vendor documents: reviewable evidence with status, reviewer, timestamps and expiry where applicable.
- Marketplace customer access: reuse the existing `User` identity where compatible; do not create a second password/authentication system. Customer profiles and marketplace preferences are separate from vendor businesses and property organisations.

A vendor business is global to the marketplace. Its relationships with property organisations are private and independently authorised. One organisation's approval, rates, notes or job history must never be visible to another organisation or to the public.

## 3. Multi-country foundation

Country must be explicit on country-dependent records. Do not infer country from phone number, currency or user location.

Initial supported countries:
- `ZA` — South Africa; default marketplace currency `ZAR`.
- `ZW` — Zimbabwe; default marketplace currency `USD` initially, while allowing additional supported currencies when payment and pricing rules are confirmed.

Store currency as an ISO 4217 code on every monetary amount or commercial agreement. Do not assume a single global currency and do not aggregate amounts across currencies without an explicit exchange-rate source and conversion timestamp.

Store phone numbers in normalized international E.164 form where valid, while retaining a display form if needed. Country-specific registration, tax, business verification and payment requirements must be represented as configurable country rules rather than scattered conditionals.

Geographic records should distinguish country, first-level administrative area (province/state), locality/city and suburb/district. Keep vendor service coverage distinct from the vendor's registered business address. Do not require exact public display of a vendor's private street address.

## 4. Tenancy and access boundaries

There are three separate scopes:

1. **Marketplace-global vendor identity:** public profile and approved public service information.
2. **Vendor-business membership scope:** only authorised vendor members can manage that business, its staff, documents, services and jobs.
3. **Property-organisation relationship scope:** each property organisation can see and manage only its own vendor relationship, approvals, private notes, agreed rates and work history.

Use policy-based authorisation and explicit query scoping. Never rely on frontend filtering. Never trust an organisation identifier supplied by the client without deriving and verifying the caller's active membership and authority.

Do not add vendor business IDs to the existing user's legacy `organization_id`. Reuse the existing authenticated user identity, but add explicit vendor membership and organisation relationship records.

## 5. API boundary

Keep marketplace endpoints under the existing API versioning convention, grouped under a vendor-network namespace. Proposed initial surface:

- `GET /api/v1/service_categories`
- `POST /api/v1/vendor_businesses` — authenticated self-registration
- `GET /api/v1/vendor_businesses/:id`
- `PATCH /api/v1/vendor_businesses/:id`
- `GET /api/v1/vendors` — public, published vendor discovery with bounded filters
- `GET /api/v1/vendors/:id` — public profile serializer
- `POST /api/v1/vendor_businesses/:id/services`
- `POST /api/v1/vendor_businesses/:id/service_areas`
- `GET /api/v1/organisations/:organisation_id/vendors` — organisation-scoped directory
- `POST /api/v1/organisations/:organisation_id/vendor_invitations`
- `PATCH /api/v1/organisations/:organisation_id/vendors/:vendor_business_id` — relationship state/terms

These are design targets, not claims that routes already exist. Final route names must follow repository conventions and policy patterns after implementation inspection.

Use separate serializers for public vendor profiles, vendor-member management and property-organisation relationship views. Do not expose verification documents, private contact data, internal notes, negotiated rates or another organisation's relationship data through public responses.

## 6. Integration with property maintenance

The first marketplace foundation must not duplicate `MaintenanceRequest`, `Party`, `Document`, property, lease or audit domains.

When integration is implemented:
- A property organisation selects or invites a vendor through its own `VendorOrganisationRelationship`.
- A maintenance request may reference the selected vendor business through a validated relationship.
- Work assignment, quotations, approvals, completion, invoices and payments remain distinct lifecycle facts.
- Vendor access to a job is explicitly granted and scoped to that job; it does not grant access to the property's wider portfolio, tenants, leases or internal records.
- Preserve the existing maintenance specification's distinctions between estimate, quotation, approval, actual cost, payment, classification and financial responsibility.

Read and follow `docs/MAINTENANCE_MANAGEMENT_SPEC.md` before implementing maintenance/vendor job integration.

## 7. Delivery sequence

1. Confirm and document domain boundaries and current authentication/authorisation constraints.
2. Add country and service-category reference foundations only where justified by current schema inspection.
3. Add vendor business, vendor membership and organisation relationship data models with foreign keys, unique constraints, indexes and audit coverage.
4. Implement self-registration and manager-created/invited vendor flows.
5. Implement vendor profile, services, service areas and document verification.
6. Implement public discovery with safe geographic filters.
7. Implement private organisation networks and approvals.
8. Build the separate Vendor Network frontend against the API.
9. Integrate approved vendor relationships with property maintenance.
10. Add customer booking/quotation flows and mobile clients.

## 8. Initial acceptance criteria

- A user can own or belong to a vendor business without becoming a member of a property-management organisation.
- A vendor business can have multiple service categories and service areas in ZA and ZW.
- The same vendor business can have independent relationships with multiple property organisations.
- One organisation cannot read or modify another organisation's private vendor relationship.
- Public discovery exposes only explicitly published profile fields.
- Country and currency are explicit; no cross-currency totals are silently calculated.
- Existing PropaKeep authentication, organisation registration and maintenance behaviour remain compatible.
- All meaningful permissions and relationship changes are covered by request/model tests and audit requirements.
