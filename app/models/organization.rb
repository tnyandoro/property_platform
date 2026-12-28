class Organization < ApplicationRecord
  has_many :users, inverse_of: :legacy_organization
  has_many :organization_memberships, dependent: :restrict_with_error
  has_many :members, through: :organization_memberships, source: :user
  has_many :organization_vendor_relationships, dependent: :restrict_with_error
  has_many :vendor_businesses, through: :organization_vendor_relationships
  has_many :parties
  has_many :party_accounts, dependent: :restrict_with_error
  has_many :tenant_profiles, dependent: :restrict_with_error
  has_many :tenant_invitations, dependent: :restrict_with_error
  has_many :lease_renewal_proposals, dependent: :restrict_with_error
  has_many :lease_extension_requests, dependent: :restrict_with_error
  has_many :property_photos, dependent: :restrict_with_error
  has_many :maintenance_request_updates, dependent: :restrict_with_error
  has_many :tenant_notifications, dependent: :restrict_with_error
  has_many :properties
  has_many :property_ownerships
  has_many :buildings
  has_many :units
  has_many :rooms
  has_many :property_items
  has_many :item_types
  has_many :inspections
  has_many :inspection_amendments
  has_many :inspection_photos
  has_many :property_assignments
  has_many :leases
  has_many :maintenance_requests
  has_many :maintenance_schedules
  has_many :maintenance_cost_allocations
  has_many :maintenance_financial_entries
  has_many :maintenance_quotes, class_name: "MaintenanceQuote"
  has_many :maintenance_invoices, class_name: "MaintenanceInvoice"
  has_many :maintenance_payments, class_name: "MaintenancePayment"
  has_many :damage_assessments
  has_many :documents
  has_many :audit_logs
  has_one :organization_subscription, dependent: :restrict_with_error

  validates :name, presence: true, uniqueness: true
end
