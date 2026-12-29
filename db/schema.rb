# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_29_213000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pgcrypto"

  create_table "access_token_revocations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "token_id", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_access_token_revocations_on_expires_at"
    t.index ["token_id"], name: "index_access_token_revocations_on_token_id", unique: true
    t.index ["user_id", "expires_at"], name: "index_access_token_revocations_on_user_id_and_expires_at"
    t.index ["user_id"], name: "index_access_token_revocations_on_user_id"
  end

  create_table "active_storage_attachments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.uuid "record_id", null: false
    t.uuid "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "audit_logs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "actor_id"
    t.string "auditable_type", null: false
    t.uuid "auditable_id", null: false
    t.string "action", null: false
    t.jsonb "changes_payload", default: {}
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "occurred_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["actor_id"], name: "index_audit_logs_on_actor_id"
    t.index ["occurred_at"], name: "index_audit_logs_on_occurred_at"
    t.index ["organization_id", "actor_id"], name: "index_audit_logs_on_organization_id_and_actor_id"
    t.index ["organization_id", "auditable_type", "auditable_id"], name: "idx_audit_logs_on_org_auditable"
    t.index ["organization_id"], name: "index_audit_logs_on_organization_id"
    t.check_constraint "action::text = ANY (ARRAY['create'::character varying::text, 'update'::character varying::text, 'destroy'::character varying::text, 'lock'::character varying::text, 'unlock'::character varying::text])", name: "audit_logs_action_check"
  end

  create_table "buildings", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "building_type"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "name", null: false
    t.uuid "organization_id", null: false
    t.uuid "property_id", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "property_id"], name: "index_buildings_on_organization_id_and_property_id"
    t.index ["organization_id"], name: "index_buildings_on_organization_id"
    t.index ["property_id"], name: "index_buildings_on_property_id"
  end

  create_table "countries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "iso_code", limit: 2, null: false
    t.string "name", null: false
    t.string "phone_calling_code", limit: 5, null: false
    t.uuid "default_currency_id", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["default_currency_id"], name: "index_countries_on_default_currency_id"
    t.index ["iso_code"], name: "index_countries_on_iso_code", unique: true
    t.check_constraint "iso_code::text ~ '^[A-Z]{2}$'::text", name: "countries_iso_code_format"
  end

  create_table "country_currencies", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "country_id", null: false
    t.uuid "currency_id", null: false
    t.boolean "is_default", default: false, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["country_id", "currency_id"], name: "index_country_currencies_on_country_id_and_currency_id", unique: true
    t.index ["country_id", "is_default"], name: "index_country_currencies_one_default_per_country", unique: true, where: "(is_default = true)"
    t.index ["country_id"], name: "index_country_currencies_on_country_id"
    t.index ["currency_id"], name: "index_country_currencies_on_currency_id"
  end

  create_table "currencies", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "code", limit: 3, null: false
    t.string "name", null: false
    t.string "symbol", null: false
    t.integer "decimal_places", default: 2, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_currencies_on_code", unique: true
    t.check_constraint "code::text ~ '^[A-Z]{3}$'::text", name: "currencies_iso_code_format"
    t.check_constraint "decimal_places >= 0 AND decimal_places <= 4", name: "currencies_decimal_places_range"
  end

  create_table "customer_saved_vendors", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "vendor_business_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "created_at", "id"], name: "index_customer_saved_vendors_on_user_and_created_at"
    t.index ["user_id", "vendor_business_id"], name: "index_customer_saved_vendors_on_user_and_vendor", unique: true
    t.index ["user_id"], name: "index_customer_saved_vendors_on_user_id"
    t.index ["vendor_business_id"], name: "index_customer_saved_vendors_on_vendor_business_id"
  end

  create_table "damage_assessments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "property_id", null: false
    t.uuid "inspection_id"
    t.uuid "inspection_item_id"
    t.uuid "assessed_by_id", null: false
    t.string "severity", default: "minor", null: false
    t.string "responsibility", default: "unknown", null: false
    t.text "description", null: false
    t.decimal "estimated_cost", precision: 12, scale: 2
    t.decimal "agreed_cost", precision: 12, scale: 2
    t.date "assessed_on", null: false
    t.string "status", default: "open", null: false
    t.text "resolution_notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assessed_by_id"], name: "index_damage_assessments_on_assessed_by_id"
    t.index ["inspection_id"], name: "index_damage_assessments_on_inspection_id"
    t.index ["inspection_item_id"], name: "index_damage_assessments_on_inspection_item_id"
    t.index ["organization_id", "property_id"], name: "index_damage_assessments_on_organization_id_and_property_id"
    t.index ["organization_id", "status"], name: "index_damage_assessments_on_organization_id_and_status"
    t.index ["organization_id"], name: "index_damage_assessments_on_organization_id"
    t.index ["property_id"], name: "index_damage_assessments_on_property_id"
    t.check_constraint "responsibility::text = ANY (ARRAY['landlord'::character varying::text, 'tenant'::character varying::text, 'shared'::character varying::text, 'unknown'::character varying::text])", name: "damage_assessments_responsibility_check"
    t.check_constraint "severity::text = ANY (ARRAY['minor'::character varying::text, 'moderate'::character varying::text, 'severe'::character varying::text, 'critical'::character varying::text])", name: "damage_assessments_severity_check"
    t.check_constraint "status::text = ANY (ARRAY['open'::character varying::text, 'under_review'::character varying::text, 'agreed'::character varying::text, 'disputed'::character varying::text, 'resolved'::character varying::text, 'written_off'::character varying::text])", name: "damage_assessments_status_check"
  end

  create_table "documents", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "uploaded_by_id", null: false
    t.uuid "property_id"
    t.uuid "lease_id"
    t.uuid "inspection_id"
    t.uuid "maintenance_request_id"
    t.uuid "damage_assessment_id"
    t.string "document_type", null: false
    t.string "title", null: false
    t.string "storage_key", null: false
    t.string "content_type"
    t.integer "file_size_bytes"
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "property_ownership_id"
    t.uuid "maintenance_financial_entry_id"
    t.string "visibility", default: "internal", null: false
    t.datetime "published_at"
    t.uuid "published_by_id"
    t.index ["maintenance_financial_entry_id"], name: "index_documents_on_maintenance_financial_entry_id"
    t.index ["maintenance_request_id"], name: "index_documents_on_maintenance_request_id"
    t.index ["organization_id", "document_type"], name: "index_documents_on_organization_id_and_document_type"
    t.index ["organization_id", "inspection_id"], name: "index_documents_on_organization_id_and_inspection_id"
    t.index ["organization_id", "lease_id"], name: "index_documents_on_organization_id_and_lease_id"
    t.index ["organization_id", "property_id"], name: "index_documents_on_organization_id_and_property_id"
    t.index ["organization_id", "property_ownership_id"], name: "index_documents_on_org_and_property_ownership"
    t.index ["organization_id"], name: "index_documents_on_organization_id"
    t.index ["property_ownership_id"], name: "index_documents_on_property_ownership_id"
    t.index ["published_by_id"], name: "index_documents_on_published_by_id"
    t.index ["uploaded_by_id"], name: "index_documents_on_uploaded_by_id"
    t.check_constraint "property_id IS NOT NULL OR lease_id IS NOT NULL OR inspection_id IS NOT NULL OR maintenance_request_id IS NOT NULL OR maintenance_financial_entry_id IS NOT NULL OR damage_assessment_id IS NOT NULL OR property_ownership_id IS NOT NULL", name: "documents_must_have_parent"
    t.check_constraint "visibility::text <> 'tenant_visible'::text OR published_at IS NOT NULL AND published_by_id IS NOT NULL", name: "documents_publication_metadata_check"
    t.check_constraint "visibility::text = ANY (ARRAY['internal'::character varying::text, 'tenant_visible'::character varying::text])", name: "documents_visibility_check"
  end

  create_table "inspection_amendments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "amended_by_id", null: false
    t.text "amended_value", null: false
    t.datetime "created_at", null: false
    t.string "field_name", null: false
    t.uuid "inspection_id", null: false
    t.uuid "inspection_item_id", null: false
    t.uuid "organization_id", null: false
    t.text "original_value"
    t.text "reason"
    t.index ["amended_by_id"], name: "index_inspection_amendments_on_amended_by_id"
    t.index ["inspection_id"], name: "index_inspection_amendments_on_inspection_id"
    t.index ["inspection_item_id"], name: "index_inspection_amendments_on_inspection_item_id"
    t.index ["organization_id", "inspection_id"], name: "idx_on_organization_id_inspection_id_455883dfcc"
    t.index ["organization_id", "inspection_item_id"], name: "idx_on_organization_id_inspection_item_id_7a7c08c8f1"
    t.index ["organization_id"], name: "index_inspection_amendments_on_organization_id"
  end

  create_table "inspection_items", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "condition", null: false
    t.integer "condition_score", null: false
    t.datetime "created_at", null: false
    t.text "damage_description"
    t.decimal "estimated_cost", precision: 12, scale: 2
    t.uuid "inspection_id", null: false
    t.uuid "inspection_room_id", null: false
    t.string "item_category"
    t.string "item_name", null: false
    t.string "item_type_name", null: false
    t.text "notes"
    t.uuid "organization_id", null: false
    t.uuid "property_item_id"
    t.string "responsibility"
    t.datetime "updated_at", null: false
    t.index ["inspection_id", "property_item_id"], name: "index_inspection_items_on_inspection_id_and_property_item_id"
    t.index ["inspection_id"], name: "index_inspection_items_on_inspection_id"
    t.index ["inspection_room_id"], name: "index_inspection_items_on_inspection_room_id"
    t.index ["organization_id", "inspection_id"], name: "index_inspection_items_on_organization_id_and_inspection_id"
    t.index ["organization_id"], name: "index_inspection_items_on_organization_id"
    t.index ["property_item_id"], name: "index_inspection_items_on_property_item_id"
    t.check_constraint "condition::text = ANY (ARRAY['good'::character varying::text, 'fair'::character varying::text, 'poor'::character varying::text, 'damaged'::character varying::text, 'missing'::character varying::text])", name: "inspection_items_condition_check"
    t.check_constraint "condition_score >= 1 AND condition_score <= 5", name: "inspection_items_condition_score_range"
    t.check_constraint "responsibility::text = ANY (ARRAY['landlord'::character varying::text, 'tenant'::character varying::text, 'shared'::character varying::text, 'unknown'::character varying::text])", name: "inspection_items_responsibility_check"
  end

  create_table "inspection_photos", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.text "caption"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.uuid "inspection_id", null: false
    t.uuid "inspection_item_id"
    t.uuid "inspection_room_id"
    t.uuid "organization_id", null: false
    t.string "storage_key", null: false
    t.datetime "taken_at"
    t.datetime "updated_at", null: false
    t.index ["inspection_id"], name: "index_inspection_photos_on_inspection_id"
    t.index ["inspection_item_id"], name: "index_inspection_photos_on_inspection_item_id"
    t.index ["inspection_room_id"], name: "index_inspection_photos_on_inspection_room_id"
    t.index ["organization_id", "inspection_id"], name: "index_inspection_photos_on_organization_id_and_inspection_id"
    t.index ["organization_id"], name: "index_inspection_photos_on_organization_id"
    t.check_constraint "inspection_room_id IS NOT NULL OR inspection_item_id IS NOT NULL", name: "inspection_photos_must_have_parent"
  end

  create_table "inspection_rooms", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "building_id", null: false
    t.datetime "created_at", null: false
    t.integer "floor_number"
    t.uuid "inspection_id", null: false
    t.text "notes"
    t.uuid "organization_id", null: false
    t.uuid "property_id", null: false
    t.uuid "room_id", null: false
    t.string "room_name", null: false
    t.string "room_type", null: false
    t.uuid "unit_id", null: false
    t.datetime "updated_at", null: false
    t.index ["inspection_id", "room_id"], name: "index_inspection_rooms_on_inspection_id_and_room_id", unique: true
    t.index ["inspection_id"], name: "index_inspection_rooms_on_inspection_id"
    t.index ["organization_id", "inspection_id"], name: "index_inspection_rooms_on_organization_id_and_inspection_id"
    t.index ["organization_id", "property_id"], name: "index_inspection_rooms_on_organization_id_and_property_id"
    t.index ["organization_id"], name: "index_inspection_rooms_on_organization_id"
    t.index ["room_id"], name: "index_inspection_rooms_on_room_id"
  end

  create_table "inspections", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "inspected_on"
    t.string "inspection_type", null: false
    t.uuid "inspector_id", null: false
    t.datetime "locked_at"
    t.text "notes"
    t.uuid "organization_id", null: false
    t.uuid "property_id", null: false
    t.date "scheduled_on"
    t.string "status", default: "draft", null: false
    t.datetime "updated_at", null: false
    t.index ["inspector_id"], name: "index_inspections_on_inspector_id"
    t.index ["organization_id", "inspection_type"], name: "index_inspections_on_organization_id_and_inspection_type"
    t.index ["organization_id", "property_id"], name: "index_inspections_on_organization_id_and_property_id"
    t.index ["organization_id", "status"], name: "index_inspections_on_organization_id_and_status"
    t.index ["organization_id"], name: "index_inspections_on_organization_id"
    t.index ["property_id"], name: "index_inspections_on_property_id"
    t.check_constraint "inspection_type::text = ANY (ARRAY['move_in'::character varying::text, 'move_out'::character varying::text, 'routine'::character varying::text, 'periodic'::character varying::text])", name: "inspections_inspection_type_check"
    t.check_constraint "status::text = ANY (ARRAY['draft'::character varying::text, 'in_progress'::character varying::text, 'completed'::character varying::text, 'locked'::character varying::text])", name: "inspections_status_check"
  end

  create_table "item_types", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "name", null: false
    t.uuid "organization_id", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "category"], name: "index_item_types_on_organization_id_and_category"
    t.index ["organization_id", "name"], name: "index_item_types_on_organization_id_and_name", unique: true
    t.index ["organization_id"], name: "index_item_types_on_organization_id"
  end

  create_table "lease_extension_requests", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "lease_id", null: false
    t.uuid "tenant_profile_id", null: false
    t.uuid "requested_by_id", null: false
    t.uuid "responded_by_id"
    t.uuid "lease_renewal_proposal_id"
    t.date "requested_end_date"
    t.text "message"
    t.string "status", default: "pending", null: false
    t.datetime "responded_at"
    t.text "response_notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lease_id"], name: "index_lease_extension_requests_on_lease_id"
    t.index ["lease_renewal_proposal_id"], name: "index_lease_extension_requests_on_lease_renewal_proposal_id"
    t.index ["organization_id", "lease_id", "status"], name: "idx_lease_extension_requests_scope"
    t.index ["organization_id"], name: "index_lease_extension_requests_on_organization_id"
    t.index ["requested_by_id"], name: "index_lease_extension_requests_on_requested_by_id"
    t.index ["responded_by_id"], name: "index_lease_extension_requests_on_responded_by_id"
    t.index ["tenant_profile_id"], name: "index_lease_extension_requests_on_tenant_profile_id"
    t.check_constraint "(responded_at IS NULL) = (responded_by_id IS NULL)", name: "lease_extension_requests_response_metadata_check"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'proposal_created'::character varying::text, 'rejected'::character varying::text, 'withdrawn'::character varying::text, 'closed'::character varying::text])", name: "lease_extension_requests_status_check"
  end

  create_table "lease_renewal_proposals", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "lease_id", null: false
    t.uuid "created_by_id", null: false
    t.uuid "responded_by_id"
    t.uuid "resulting_lease_id"
    t.uuid "document_id"
    t.integer "version_number", null: false
    t.date "proposed_start_date", null: false
    t.date "proposed_end_date", null: false
    t.decimal "proposed_monthly_rent", precision: 15, scale: 2, null: false
    t.string "rent_currency", default: "ZAR", null: false
    t.text "proposed_terms"
    t.string "status", default: "draft", null: false
    t.datetime "expires_at"
    t.datetime "responded_at"
    t.string "response_notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_lease_renewal_proposals_on_created_by_id"
    t.index ["document_id"], name: "index_lease_renewal_proposals_on_document_id"
    t.index ["lease_id", "version_number"], name: "idx_lease_renewal_proposals_version", unique: true
    t.index ["lease_id"], name: "index_lease_renewal_proposals_on_lease_id"
    t.index ["organization_id"], name: "index_lease_renewal_proposals_on_organization_id"
    t.index ["responded_by_id"], name: "index_lease_renewal_proposals_on_responded_by_id"
    t.index ["resulting_lease_id"], name: "index_lease_renewal_proposals_on_resulting_lease_id", unique: true
    t.check_constraint "(responded_at IS NULL) = (responded_by_id IS NULL) OR status::text = 'expired'::text", name: "lease_renewal_proposals_response_metadata_check"
    t.check_constraint "rent_currency::text ~ '^[A-Z]{3}$'::text", name: "lease_renewal_proposals_currency_check"
    t.check_constraint "status::text = ANY (ARRAY['draft'::character varying::text, 'offered'::character varying::text, 'accepted'::character varying::text, 'rejected'::character varying::text, 'expired'::character varying::text, 'withdrawn'::character varying::text])", name: "lease_renewal_proposals_status_check"
    t.check_constraint "version_number > 0 AND proposed_end_date >= proposed_start_date AND proposed_monthly_rent >= 0::numeric", name: "lease_renewal_proposals_terms_check"
  end

  create_table "leases", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "property_id", null: false
    t.uuid "unit_id", null: false
    t.uuid "tenant_id", null: false
    t.string "status", default: "draft", null: false
    t.string "lease_type", default: "fixed_term", null: false
    t.date "start_date", null: false
    t.date "end_date"
    t.date "signed_date"
    t.decimal "monthly_rent", precision: 15, scale: 2, null: false
    t.decimal "deposit_amount", precision: 15, scale: 2
    t.string "rent_currency", default: "ZAR"
    t.integer "notice_period_days", default: 30
    t.text "terms_summary"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "previous_lease_id"
    t.index ["organization_id", "status"], name: "index_leases_on_organization_id_and_status"
    t.index ["organization_id", "tenant_id"], name: "index_leases_on_organization_id_and_tenant_id"
    t.index ["organization_id", "unit_id"], name: "index_leases_on_organization_id_and_unit_id"
    t.index ["organization_id"], name: "index_leases_on_organization_id"
    t.index ["previous_lease_id"], name: "index_leases_on_previous_lease_id", unique: true
    t.index ["property_id"], name: "index_leases_on_property_id"
    t.index ["tenant_id"], name: "index_leases_on_tenant_id"
    t.index ["unit_id"], name: "index_leases_on_unit_id"
    t.check_constraint "lease_type::text = ANY (ARRAY['fixed_term'::character varying::text, 'month_to_month'::character varying::text, 'periodic'::character varying::text])", name: "leases_lease_type_check"
    t.check_constraint "status::text = ANY (ARRAY['draft'::character varying::text, 'active'::character varying::text, 'expired'::character varying::text, 'terminated'::character varying::text, 'cancelled'::character varying::text])", name: "leases_status_check"
  end

  create_table "linkwa_checkouts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_subscription_id", null: false
    t.string "plan_code", null: false
    t.string "billing_interval", null: false
    t.integer "amount_cents", null: false
    t.string "currency", null: false
    t.string "status", default: "creating", null: false
    t.string "external_payment_link_id"
    t.text "checkout_url"
    t.jsonb "provider_response", default: {}, null: false
    t.text "failure_reason"
    t.datetime "provider_created_at"
    t.datetime "paid_at"
    t.datetime "completed_at"
    t.datetime "expires_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["external_payment_link_id"], name: "index_linkwa_checkouts_on_external_payment_link_id", unique: true, where: "(external_payment_link_id IS NOT NULL)"
    t.index ["organization_subscription_id"], name: "index_linkwa_checkouts_on_organization_subscription_id"
    t.index ["organization_subscription_id"], name: "index_linkwa_checkouts_one_pending_per_subscription", unique: true, where: "((status)::text = ANY (ARRAY[('creating'::character varying)::text, ('pending'::character varying)::text]))"
    t.check_constraint "amount_cents > 0", name: "linkwa_checkouts_amount_positive"
    t.check_constraint "billing_interval::text = ANY (ARRAY['monthly'::character varying::text, 'annual'::character varying::text])", name: "linkwa_checkouts_billing_interval_check"
    t.check_constraint "currency::text = ANY (ARRAY['USD'::character varying::text, 'ZAR'::character varying::text])", name: "linkwa_checkouts_currency_check"
    t.check_constraint "plan_code::text = ANY (ARRAY['starter'::character varying::text, 'growth'::character varying::text, 'professional'::character varying::text])", name: "linkwa_checkouts_plan_code_check"
    t.check_constraint "status::text = ANY (ARRAY['creating'::character varying::text, 'pending'::character varying::text, 'paid'::character varying::text, 'review'::character varying::text, 'failed'::character varying::text, 'expired'::character varying::text, 'cancelled'::character varying::text])", name: "linkwa_checkouts_status_check"
  end

  create_table "linkwa_payments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_subscription_id", null: false
    t.string "payment_reference", null: false
    t.string "receipt_id"
    t.string "external_payment_link_id", null: false
    t.integer "amount_cents", null: false
    t.string "currency", null: false
    t.string "status", default: "pending", null: false
    t.datetime "paid_at"
    t.jsonb "payload", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "linkwa_checkout_id"
    t.index ["external_payment_link_id"], name: "index_linkwa_payments_on_external_payment_link_id"
    t.index ["linkwa_checkout_id"], name: "index_linkwa_payments_on_linkwa_checkout_id"
    t.index ["organization_subscription_id"], name: "index_linkwa_payments_on_organization_subscription_id"
    t.index ["payment_reference"], name: "index_linkwa_payments_on_payment_reference", unique: true
    t.check_constraint "amount_cents > 0", name: "linkwa_payments_amount_positive"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'paid'::character varying::text, 'review'::character varying::text])", name: "linkwa_payments_status_check"
  end

  create_table "maintenance_cost_allocations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "maintenance_request_id", null: false
    t.uuid "party_id"
    t.uuid "approved_by_id", null: false
    t.string "responsible_party", null: false
    t.string "status", default: "approved", null: false
    t.decimal "allocated_amount", precision: 12, scale: 2, null: false
    t.string "currency", null: false
    t.text "rationale", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "allocation_percentage", precision: 5, scale: 2
    t.datetime "approved_at"
    t.uuid "lease_id"
    t.uuid "property_ownership_id"
    t.index ["approved_by_id"], name: "index_maintenance_cost_allocations_on_approved_by_id"
    t.index ["lease_id"], name: "index_maintenance_cost_allocations_on_lease_id"
    t.index ["maintenance_request_id"], name: "index_maintenance_cost_allocations_on_maintenance_request_id"
    t.index ["organization_id", "maintenance_request_id"], name: "idx_maint_alloc_org_request"
    t.index ["organization_id"], name: "index_maintenance_cost_allocations_on_organization_id"
    t.index ["party_id"], name: "index_maintenance_cost_allocations_on_party_id"
    t.index ["property_ownership_id"], name: "index_maintenance_cost_allocations_on_property_ownership_id"
    t.check_constraint "allocated_amount >= 0::numeric", name: "maintenance_cost_allocations_amount_check"
    t.check_constraint "allocation_percentage IS NULL OR allocation_percentage >= 0::numeric AND allocation_percentage <= 100::numeric", name: "maintenance_cost_allocations_percentage_check"
    t.check_constraint "responsible_party::text = ANY (ARRAY['owner'::character varying::text, 'tenant'::character varying::text, 'shared'::character varying::text, 'other'::character varying::text, 'organization'::character varying::text, 'third_party'::character varying::text])", name: "maintenance_cost_allocations_party_check"
    t.check_constraint "status::text = ANY (ARRAY['approved'::character varying::text, 'superseded'::character varying::text])", name: "maintenance_cost_allocations_status_check"
  end

  create_table "maintenance_financial_entries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "maintenance_request_id", null: false
    t.uuid "party_id"
    t.uuid "recorded_by_id", null: false
    t.string "entry_type", null: false
    t.decimal "amount", precision: 12, scale: 2, null: false
    t.string "currency", null: false
    t.date "occurred_on", null: false
    t.string "reference"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "type"
    t.string "status", default: "recorded", null: false
    t.date "valid_until"
    t.date "due_on"
    t.string "invoice_reference"
    t.datetime "decision_at"
    t.text "decision_reason"
    t.uuid "decision_by_id"
    t.uuid "invoice_id"
    t.index ["decision_by_id"], name: "index_maintenance_financial_entries_on_decision_by_id"
    t.index ["invoice_id"], name: "index_maintenance_financial_entries_on_invoice_id"
    t.index ["maintenance_request_id"], name: "idx_maintenance_entries_one_selected_quote", unique: true, where: "(((type)::text = 'MaintenanceQuote'::text) AND ((status)::text = 'selected'::text))"
    t.index ["maintenance_request_id"], name: "index_maintenance_financial_entries_on_maintenance_request_id"
    t.index ["organization_id", "maintenance_request_id", "entry_type"], name: "idx_maint_finance_org_req_type"
    t.index ["organization_id", "party_id", "invoice_reference"], name: "idx_maintenance_invoice_reference", unique: true, where: "(((type)::text = 'MaintenanceInvoice'::text) AND (invoice_reference IS NOT NULL) AND ((invoice_reference)::text <> ''::text))"
    t.index ["organization_id"], name: "index_maintenance_financial_entries_on_organization_id"
    t.index ["party_id"], name: "index_maintenance_financial_entries_on_party_id"
    t.index ["recorded_by_id"], name: "index_maintenance_financial_entries_on_recorded_by_id"
    t.check_constraint "amount >= 0::numeric", name: "maintenance_financial_entries_amount_check"
    t.check_constraint "entry_type::text = ANY (ARRAY['quotation'::character varying::text, 'invoice'::character varying::text, 'payment'::character varying::text])", name: "maintenance_financial_entries_type_check"
    t.check_constraint "status::text = ANY (ARRAY['recorded'::character varying::text, 'draft'::character varying::text, 'received'::character varying::text, 'selected'::character varying::text, 'rejected'::character varying::text, 'expired'::character varying::text, 'superseded'::character varying::text, 'approved'::character varying::text, 'partially_paid'::character varying::text, 'paid'::character varying::text, 'overdue'::character varying::text, 'disputed'::character varying::text, 'cancelled'::character varying::text, 'pending'::character varying::text, 'failed'::character varying::text])", name: "maintenance_financial_entries_status_check"
    t.check_constraint "type IS NULL AND invoice_id IS NULL OR type::text = 'MaintenancePayment'::text AND invoice_id IS NOT NULL OR (type::text = ANY (ARRAY['MaintenanceQuote'::character varying::text, 'MaintenanceInvoice'::character varying::text])) AND invoice_id IS NULL", name: "maintenance_financial_entries_payment_invoice_check"
    t.check_constraint "type IS NULL OR (type::text = ANY (ARRAY['MaintenanceQuote'::character varying::text, 'MaintenanceInvoice'::character varying::text, 'MaintenancePayment'::character varying::text]))", name: "maintenance_financial_entries_sti_type_check"
    t.check_constraint "type IS NULL OR type::text = 'MaintenanceQuote'::text AND entry_type::text = 'quotation'::text OR type::text = 'MaintenanceInvoice'::text AND entry_type::text = 'invoice'::text OR type::text = 'MaintenancePayment'::text AND entry_type::text = 'payment'::text", name: "maintenance_financial_entries_sti_entry_type_check"
  end

  create_table "maintenance_request_updates", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "maintenance_request_id", null: false
    t.uuid "author_id", null: false
    t.uuid "published_by_id"
    t.string "update_type", default: "update", null: false
    t.string "status", default: "draft", null: false
    t.text "body", null: false
    t.datetime "scheduled_start_at"
    t.datetime "scheduled_end_at"
    t.datetime "completed_at"
    t.datetime "published_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["author_id"], name: "index_maintenance_request_updates_on_author_id"
    t.index ["maintenance_request_id"], name: "index_maintenance_request_updates_on_maintenance_request_id"
    t.index ["organization_id", "maintenance_request_id", "status"], name: "idx_maintenance_updates_request_status"
    t.index ["organization_id"], name: "index_maintenance_request_updates_on_organization_id"
    t.index ["published_by_id"], name: "index_maintenance_request_updates_on_published_by_id"
    t.check_constraint "(scheduled_start_at IS NULL OR scheduled_end_at IS NULL OR scheduled_end_at >= scheduled_start_at) AND (status::text <> 'published'::text OR published_at IS NOT NULL AND published_by_id IS NOT NULL)", name: "maintenance_request_updates_timing_publication_check"
    t.check_constraint "status::text = ANY (ARRAY['draft'::character varying::text, 'published'::character varying::text, 'withdrawn'::character varying::text])", name: "maintenance_request_updates_status_check"
    t.check_constraint "update_type::text = ANY (ARRAY['status'::character varying::text, 'update'::character varying::text, 'scheduled_visit'::character varying::text, 'completion'::character varying::text])", name: "maintenance_request_updates_type_check"
  end

  create_table "maintenance_requests", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "property_id", null: false
    t.uuid "unit_id"
    t.uuid "room_id"
    t.uuid "reported_by_id", null: false
    t.uuid "assigned_to_id"
    t.string "title", null: false
    t.text "description"
    t.string "category"
    t.string "priority", default: "medium", null: false
    t.string "status", default: "open", null: false
    t.datetime "reported_at", null: false
    t.datetime "acknowledged_at"
    t.datetime "resolved_at"
    t.datetime "closed_at"
    t.decimal "estimated_cost", precision: 12, scale: 2
    t.decimal "actual_cost", precision: 12, scale: 2
    t.text "resolution_notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "lease_id"
    t.uuid "contractor_id"
    t.uuid "source_inspection_id"
    t.uuid "source_inspection_item_id"
    t.uuid "source_damage_assessment_id"
    t.uuid "maintenance_schedule_id"
    t.uuid "approved_by_id"
    t.uuid "responsibility_reviewed_by_id"
    t.uuid "closed_by_id"
    t.string "classification", default: "undetermined", null: false
    t.string "responsibility_status", default: "pending_review", null: false
    t.text "responsibility_notes"
    t.text "approval_notes"
    t.text "rejection_reason"
    t.text "cancellation_reason"
    t.string "source_type", default: "manager", null: false
    t.date "scheduled_on"
    t.date "target_completion_on"
    t.datetime "actual_started_at"
    t.date "occurrence_on"
    t.decimal "approved_cost", precision: 12, scale: 2
    t.string "currency", default: "ZAR", null: false
    t.datetime "approved_at"
    t.datetime "responsibility_reviewed_at"
    t.string "suggested_responsibility", default: "unknown", null: false
    t.uuid "rejected_by_id"
    t.uuid "verified_by_id"
    t.datetime "rejected_at"
    t.datetime "verified_at"
    t.date "overdue_notified_for"
    t.index ["approved_by_id"], name: "index_maintenance_requests_on_approved_by_id"
    t.index ["assigned_to_id"], name: "index_maintenance_requests_on_assigned_to_id"
    t.index ["closed_by_id"], name: "index_maintenance_requests_on_closed_by_id"
    t.index ["contractor_id"], name: "index_maintenance_requests_on_contractor_id"
    t.index ["lease_id"], name: "index_maintenance_requests_on_lease_id"
    t.index ["maintenance_schedule_id", "occurrence_on"], name: "idx_maintenance_requests_schedule_occurrence", unique: true, where: "((maintenance_schedule_id IS NOT NULL) AND (occurrence_on IS NOT NULL))"
    t.index ["organization_id", "priority"], name: "index_maintenance_requests_on_organization_id_and_priority"
    t.index ["organization_id", "property_id"], name: "index_maintenance_requests_on_organization_id_and_property_id"
    t.index ["organization_id", "status"], name: "index_maintenance_requests_on_organization_id_and_status"
    t.index ["organization_id"], name: "index_maintenance_requests_on_organization_id"
    t.index ["property_id"], name: "index_maintenance_requests_on_property_id"
    t.index ["rejected_by_id"], name: "index_maintenance_requests_on_rejected_by_id"
    t.index ["reported_by_id"], name: "index_maintenance_requests_on_reported_by_id"
    t.index ["responsibility_reviewed_by_id"], name: "index_maintenance_requests_on_responsibility_reviewed_by_id"
    t.index ["room_id"], name: "index_maintenance_requests_on_room_id"
    t.index ["source_damage_assessment_id"], name: "idx_maint_req_source_damage_assessment", unique: true, where: "(source_damage_assessment_id IS NOT NULL)"
    t.index ["source_inspection_id"], name: "index_maintenance_requests_on_source_inspection_id"
    t.index ["source_inspection_item_id"], name: "idx_maint_req_source_inspection_item", unique: true, where: "(source_inspection_item_id IS NOT NULL)"
    t.index ["target_completion_on"], name: "idx_maint_requests_target_completion", where: "(target_completion_on IS NOT NULL)"
    t.index ["unit_id"], name: "index_maintenance_requests_on_unit_id"
    t.index ["verified_by_id"], name: "index_maintenance_requests_on_verified_by_id"
    t.check_constraint "(estimated_cost IS NULL OR estimated_cost >= 0::numeric) AND (approved_cost IS NULL OR approved_cost >= 0::numeric) AND (actual_cost IS NULL OR actual_cost >= 0::numeric)", name: "maintenance_requests_costs_check"
    t.check_constraint "classification::text = ANY (ARRAY['wear_and_tear'::character varying::text, 'accidental_damage'::character varying::text, 'negligence'::character varying::text, 'misuse'::character varying::text, 'structural_deterioration'::character varying::text, 'preventative_maintenance'::character varying::text, 'breakdown'::character varying::text, 'improvement'::character varying::text, 'compliance_safety'::character varying::text, 'other'::character varying::text, 'undetermined'::character varying::text])", name: "maintenance_requests_classification_check"
    t.check_constraint "priority::text = ANY (ARRAY['low'::character varying::text, 'medium'::character varying::text, 'high'::character varying::text, 'urgent'::character varying::text])", name: "maintenance_requests_priority_check"
    t.check_constraint "responsibility_status::text = ANY (ARRAY['pending_review'::character varying::text, 'approved'::character varying::text, 'disputed'::character varying::text])", name: "maintenance_requests_responsibility_status_check"
    t.check_constraint "source_type::text = ANY (ARRAY['tenant_request'::character varying::text, 'schedule'::character varying::text, 'inspection'::character varying::text, 'damage_assessment'::character varying::text, 'manager'::character varying::text, 'other'::character varying::text])", name: "maintenance_requests_source_type_check"
    t.check_constraint "status::text = ANY (ARRAY['open'::character varying::text, 'acknowledged'::character varying::text, 'awaiting_approval'::character varying::text, 'approved'::character varying::text, 'scheduled'::character varying::text, 'in_progress'::character varying::text, 'resolved'::character varying::text, 'closed'::character varying::text, 'rejected'::character varying::text, 'disputed'::character varying::text, 'cancelled'::character varying::text])", name: "maintenance_requests_status_check"
    t.check_constraint "suggested_responsibility::text = ANY (ARRAY['owner'::character varying::text, 'tenant'::character varying::text, 'shared'::character varying::text, 'organization'::character varying::text, 'third_party'::character varying::text, 'unknown'::character varying::text])", name: "maintenance_requests_suggested_responsibility_check"
  end

  create_table "maintenance_schedules", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "property_id", null: false
    t.uuid "unit_id"
    t.uuid "assigned_to_id"
    t.uuid "contractor_id"
    t.uuid "created_by_id", null: false
    t.string "title", null: false
    t.text "description"
    t.string "category"
    t.string "priority", default: "medium", null: false
    t.string "classification", default: "undetermined", null: false
    t.string "suggested_responsibility", default: "pending", null: false
    t.string "frequency", default: "once", null: false
    t.integer "interval_months"
    t.date "starts_on", null: false
    t.date "ends_on"
    t.date "next_due_on", null: false
    t.integer "reminder_days", default: 7, null: false
    t.string "status", default: "active", null: false
    t.string "generation_mode", default: "proposed", null: false
    t.decimal "estimated_cost", precision: 12, scale: 2
    t.string "currency", default: "ZAR", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "room_id"
    t.integer "interval_value"
    t.string "interval_unit"
    t.date "target_completion_on"
    t.date "last_reminder_sent_for"
    t.date "last_overdue_notified_for"
    t.index ["assigned_to_id"], name: "index_maintenance_schedules_on_assigned_to_id"
    t.index ["contractor_id"], name: "index_maintenance_schedules_on_contractor_id"
    t.index ["created_by_id"], name: "index_maintenance_schedules_on_created_by_id"
    t.index ["next_due_on"], name: "idx_maint_schedules_active_due", where: "((status)::text = 'active'::text)"
    t.index ["organization_id", "property_id", "status"], name: "idx_maint_sched_org_property_status"
    t.index ["organization_id"], name: "index_maintenance_schedules_on_organization_id"
    t.index ["property_id"], name: "index_maintenance_schedules_on_property_id"
    t.index ["room_id"], name: "index_maintenance_schedules_on_room_id"
    t.index ["unit_id"], name: "index_maintenance_schedules_on_unit_id"
    t.check_constraint "classification::text = ANY (ARRAY['wear_and_tear'::character varying::text, 'accidental_damage'::character varying::text, 'negligence'::character varying::text, 'misuse'::character varying::text, 'structural_deterioration'::character varying::text, 'preventative_maintenance'::character varying::text, 'breakdown'::character varying::text, 'improvement'::character varying::text, 'compliance_safety'::character varying::text, 'other'::character varying::text, 'undetermined'::character varying::text])", name: "maintenance_schedules_classification_check"
    t.check_constraint "estimated_cost IS NULL OR estimated_cost >= 0::numeric", name: "maintenance_schedules_estimated_cost_check"
    t.check_constraint "frequency::text <> 'custom'::text OR interval_months IS NOT NULL OR interval_value IS NOT NULL AND interval_unit IS NOT NULL", name: "maintenance_schedules_custom_interval_check"
    t.check_constraint "frequency::text = ANY (ARRAY['once'::character varying::text, 'daily'::character varying::text, 'weekly'::character varying::text, 'monthly'::character varying::text, 'quarterly'::character varying::text, 'semi_annual'::character varying::text, 'annual'::character varying::text, 'custom'::character varying::text])", name: "maintenance_schedules_frequency_check"
    t.check_constraint "generation_mode::text = ANY (ARRAY['automatic'::character varying::text, 'proposed'::character varying::text, 'reminder_only'::character varying::text])", name: "maintenance_schedules_generation_mode_check"
    t.check_constraint "interval_months IS NULL OR interval_months > 0", name: "maintenance_schedules_interval_months_check"
    t.check_constraint "interval_unit IS NULL OR (interval_unit::text = ANY (ARRAY['day'::character varying::text, 'week'::character varying::text, 'month'::character varying::text]))", name: "maintenance_schedules_interval_unit_check"
    t.check_constraint "interval_value IS NULL OR interval_value > 0", name: "maintenance_schedules_interval_value_check"
    t.check_constraint "priority::text = ANY (ARRAY['low'::character varying::text, 'medium'::character varying::text, 'high'::character varying::text, 'urgent'::character varying::text])", name: "maintenance_schedules_priority_check"
    t.check_constraint "reminder_days >= 0", name: "maintenance_schedules_reminder_days_check"
    t.check_constraint "status::text = ANY (ARRAY['active'::character varying::text, 'paused'::character varying::text, 'completed'::character varying::text])", name: "maintenance_schedules_status_check"
    t.check_constraint "suggested_responsibility::text = ANY (ARRAY['owner'::character varying::text, 'tenant'::character varying::text, 'shared'::character varying::text, 'other'::character varying::text, 'pending'::character varying::text, 'organization'::character varying::text, 'third_party'::character varying::text, 'unknown'::character varying::text])", name: "maintenance_schedules_responsibility_check"
  end

  create_table "organization_memberships", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "user_id", null: false
    t.string "role", default: "member", null: false
    t.string "status", default: "active", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "user_id"], name: "idx_organization_memberships_org_user", unique: true
    t.index ["organization_id"], name: "index_organization_memberships_on_organization_id"
    t.index ["user_id", "status"], name: "index_organization_memberships_on_user_id_and_status"
    t.index ["user_id"], name: "index_organization_memberships_on_user_id"
    t.check_constraint "role::text = ANY (ARRAY['member'::character varying::text, 'administrator'::character varying::text])", name: "organization_memberships_role_check"
    t.check_constraint "status::text = ANY (ARRAY['active'::character varying::text, 'suspended'::character varying::text, 'revoked'::character varying::text])", name: "organization_memberships_status_check"
  end

  create_table "organization_subscriptions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.string "plan_code", null: false
    t.string "status", default: "trialing", null: false
    t.string "billing_interval", default: "monthly", null: false
    t.string "currency", default: "USD", null: false
    t.integer "price_cents", default: 0, null: false
    t.datetime "trial_started_at"
    t.datetime "trial_ends_at"
    t.datetime "current_period_starts_at"
    t.datetime "current_period_ends_at"
    t.datetime "grace_period_ends_at"
    t.datetime "cancelled_at"
    t.string "payment_provider"
    t.string "provider_customer_reference"
    t.string "provider_subscription_reference"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "provider_payment_link_id"
    t.string "checkout_url"
    t.index ["organization_id"], name: "index_organization_subscriptions_on_organization_id", unique: true
    t.index ["provider_payment_link_id"], name: "index_organization_subscriptions_on_provider_payment_link_id", unique: true
    t.check_constraint "billing_interval::text = ANY (ARRAY['monthly'::character varying::text, 'annual'::character varying::text])", name: "organization_subscriptions_billing_interval_check"
    t.check_constraint "plan_code::text = ANY (ARRAY['starter'::character varying::text, 'growth'::character varying::text, 'professional'::character varying::text, 'enterprise'::character varying::text])", name: "organization_subscriptions_plan_code_check"
    t.check_constraint "price_cents >= 0", name: "organization_subscriptions_price_cents_check"
    t.check_constraint "status::text = ANY (ARRAY['trialing'::character varying::text, 'active'::character varying::text, 'past_due'::character varying::text, 'expired'::character varying::text, 'cancelled'::character varying::text])", name: "organization_subscriptions_status_check"
  end

  create_table "organization_vendor_relationships", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "vendor_business_id", null: false
    t.uuid "created_by_id", null: false
    t.string "status", default: "pending", null: false
    t.text "notes"
    t.datetime "activated_at"
    t.datetime "terminated_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_organization_vendor_relationships_on_created_by_id"
    t.index ["organization_id", "status"], name: "idx_org_vendor_relationships_org_status"
    t.index ["organization_id", "vendor_business_id"], name: "idx_org_vendor_relationships_unique_active_pair", unique: true, where: "((status)::text <> 'terminated'::text)"
    t.index ["organization_id"], name: "index_organization_vendor_relationships_on_organization_id"
    t.index ["vendor_business_id", "status"], name: "idx_org_vendor_relationships_vendor_status"
    t.index ["vendor_business_id"], name: "index_organization_vendor_relationships_on_vendor_business_id"
    t.check_constraint "status::text = 'pending'::text AND activated_at IS NULL OR (status::text = ANY (ARRAY['active'::character varying::text, 'suspended'::character varying::text])) AND activated_at IS NOT NULL OR status::text = 'terminated'::text", name: "organization_vendor_relationships_activation_metadata_check"
    t.check_constraint "status::text = 'terminated'::text AND terminated_at IS NOT NULL OR status::text <> 'terminated'::text AND terminated_at IS NULL", name: "organization_vendor_relationships_termination_metadata_check"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'active'::character varying::text, 'suspended'::character varying::text, 'terminated'::character varying::text])", name: "organization_vendor_relationships_status_check"
  end

  create_table "organizations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_organizations_on_name", unique: true
  end

  create_table "parties", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.uuid "organization_id", null: false
    t.string "party_type", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "party_type"], name: "index_parties_on_organization_id_and_party_type"
    t.index ["organization_id"], name: "index_parties_on_organization_id"
  end

  create_table "party_accounts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "user_id", null: false
    t.uuid "party_id", null: false
    t.uuid "verified_by_id"
    t.uuid "revoked_by_id"
    t.string "status", default: "pending_verification", null: false
    t.datetime "verified_at"
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "user_id", "party_id"], name: "idx_party_accounts_org_user_party", unique: true
    t.index ["organization_id"], name: "index_party_accounts_on_organization_id"
    t.index ["party_id"], name: "index_party_accounts_on_party_id"
    t.index ["revoked_by_id"], name: "index_party_accounts_on_revoked_by_id"
    t.index ["user_id"], name: "index_party_accounts_on_user_id"
    t.index ["verified_by_id"], name: "index_party_accounts_on_verified_by_id"
    t.check_constraint "(revoked_at IS NULL) = (revoked_by_id IS NULL)", name: "party_accounts_revocation_metadata_check"
    t.check_constraint "(status::text <> 'verified'::text OR verified_at IS NOT NULL) AND (status::text <> 'revoked'::text OR revoked_at IS NOT NULL)", name: "party_accounts_status_metadata_check"
    t.check_constraint "(verified_at IS NULL) = (verified_by_id IS NULL)", name: "party_accounts_verification_metadata_check"
    t.check_constraint "status::text = ANY (ARRAY['pending_verification'::character varying::text, 'verified'::character varying::text, 'revoked'::character varying::text])", name: "party_accounts_status_check"
  end

  create_table "password_reset_rate_limits", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "key_digest", null: false
    t.datetime "window_started_at", null: false
    t.integer "request_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key_digest"], name: "index_password_reset_rate_limits_on_key_digest", unique: true
    t.index ["window_started_at"], name: "index_password_reset_rate_limits_on_window_started_at"
  end

  create_table "platform_administrator_grants", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "granted_by_id", null: false
    t.uuid "revoked_by_id"
    t.string "reason", null: false
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["granted_by_id"], name: "index_platform_administrator_grants_on_granted_by_id"
    t.index ["revoked_by_id"], name: "index_platform_administrator_grants_on_revoked_by_id"
    t.index ["user_id"], name: "idx_platform_admin_grants_active_user", unique: true, where: "(revoked_at IS NULL)"
    t.index ["user_id"], name: "index_platform_administrator_grants_on_user_id"
    t.check_constraint "(revoked_at IS NULL) = (revoked_by_id IS NULL)", name: "platform_admin_grants_revocation_metadata_check"
  end

  create_table "properties", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "address_line_1"
    t.string "address_line_2"
    t.decimal "building_size", precision: 12, scale: 2
    t.integer "cached_total_bedrooms", default: 0, null: false
    t.integer "cached_total_units", default: 0, null: false
    t.string "city"
    t.string "condition"
    t.string "country"
    t.datetime "created_at", null: false
    t.decimal "current_value", precision: 15, scale: 2
    t.text "description"
    t.decimal "land_size", precision: 12, scale: 2
    t.decimal "latitude", precision: 10, scale: 7
    t.decimal "longitude", precision: 10, scale: 7
    t.string "name", null: false
    t.uuid "organization_id", null: false
    t.decimal "original_value", precision: 15, scale: 2
    t.string "postal_code"
    t.string "property_subtype"
    t.string "property_type", null: false
    t.string "province"
    t.string "suburb"
    t.datetime "updated_at", null: false
    t.integer "year_established"
    t.string "cover_photo_url"
    t.index ["organization_id", "name"], name: "index_properties_on_organization_id_and_name"
    t.index ["organization_id"], name: "index_properties_on_organization_id"
  end

  create_table "property_assignments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "assignment_type", null: false
    t.datetime "created_at", null: false
    t.datetime "ends_at"
    t.uuid "organization_id", null: false
    t.uuid "property_id", null: false
    t.datetime "starts_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "user_id", null: false
    t.string "capabilities", default: [], null: false, array: true
    t.index ["organization_id", "property_id", "user_id"], name: "idx_property_assignments_scope", unique: true
    t.index ["organization_id", "property_id"], name: "index_property_assignments_on_organization_id_and_property_id"
    t.index ["organization_id"], name: "index_property_assignments_on_organization_id"
    t.index ["property_id"], name: "index_property_assignments_on_property_id"
    t.index ["user_id"], name: "index_property_assignments_on_user_id"
    t.check_constraint "capabilities <@ ARRAY['invite_tenants'::character varying, 'propose_lease_renewals'::character varying, 'publish_tenant_information'::character varying]", name: "property_assignments_capabilities_check"
  end

  create_table "property_items", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "building_id", null: false
    t.datetime "created_at", null: false
    t.text "description"
    t.date "installed_at"
    t.uuid "item_type_id", null: false
    t.string "name", null: false
    t.uuid "organization_id", null: false
    t.uuid "property_id", null: false
    t.uuid "room_id", null: false
    t.string "serial_number"
    t.uuid "unit_id", null: false
    t.datetime "updated_at", null: false
    t.index ["building_id"], name: "index_property_items_on_building_id"
    t.index ["item_type_id"], name: "index_property_items_on_item_type_id"
    t.index ["organization_id", "building_id"], name: "index_property_items_on_organization_id_and_building_id"
    t.index ["organization_id", "property_id"], name: "index_property_items_on_organization_id_and_property_id"
    t.index ["organization_id", "room_id"], name: "index_property_items_on_organization_id_and_room_id"
    t.index ["organization_id", "unit_id"], name: "index_property_items_on_organization_id_and_unit_id"
    t.index ["organization_id"], name: "index_property_items_on_organization_id"
    t.index ["property_id"], name: "index_property_items_on_property_id"
    t.index ["room_id"], name: "index_property_items_on_room_id"
    t.index ["unit_id"], name: "index_property_items_on_unit_id"
  end

  create_table "property_ownerships", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "end_date"
    t.text "notes"
    t.uuid "organization_id", null: false
    t.decimal "ownership_percentage", precision: 5, scale: 2, null: false
    t.uuid "party_id", null: false
    t.uuid "property_id", null: false
    t.date "start_date", null: false
    t.string "transfer_type"
    t.decimal "transfer_value", precision: 15, scale: 2
    t.datetime "updated_at", null: false
    t.decimal "valuation_at_transfer", precision: 15, scale: 2
    t.string "currency"
    t.string "transfer_reference"
    t.string "conveyancer"
    t.string "verification_status", default: "unverified", null: false
    t.datetime "verified_at"
    t.uuid "verified_by_id"
    t.index ["organization_id", "party_id"], name: "index_property_ownerships_on_organization_id_and_party_id"
    t.index ["organization_id", "property_id"], name: "index_property_ownerships_on_organization_id_and_property_id"
    t.index ["organization_id", "transfer_reference"], name: "index_property_ownerships_on_org_and_transfer_reference"
    t.index ["organization_id"], name: "index_property_ownerships_on_organization_id"
    t.index ["party_id"], name: "index_property_ownerships_on_party_id"
    t.index ["property_id", "start_date"], name: "index_property_ownerships_on_property_and_start_date"
    t.index ["property_id"], name: "index_property_ownerships_on_property_id"
    t.index ["verified_by_id"], name: "index_property_ownerships_on_verified_by_id"
    t.check_constraint "ownership_percentage > 0::numeric AND ownership_percentage <= 100::numeric", name: "property_ownerships_ownership_percentage_range"
    t.check_constraint "verification_status::text = ANY (ARRAY['unverified'::character varying::text, 'pending_review'::character varying::text, 'verified'::character varying::text])", name: "property_ownerships_verification_status_check"
  end

  create_table "property_photos", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "property_id", null: false
    t.uuid "uploaded_by_id", null: false
    t.uuid "published_by_id"
    t.string "caption"
    t.string "visibility", default: "internal", null: false
    t.integer "position", default: 0, null: false
    t.datetime "published_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "property_id", "visibility", "position"], name: "idx_property_photos_tenant_visibility"
    t.index ["organization_id"], name: "index_property_photos_on_organization_id"
    t.index ["property_id"], name: "index_property_photos_on_property_id"
    t.index ["published_by_id"], name: "index_property_photos_on_published_by_id"
    t.index ["uploaded_by_id"], name: "index_property_photos_on_uploaded_by_id"
    t.check_constraint "(visibility::text = ANY (ARRAY['internal'::character varying::text, 'tenant_visible'::character varying::text])) AND \"position\" >= 0", name: "property_photos_visibility_position_check"
    t.check_constraint "visibility::text <> 'tenant_visible'::text OR published_at IS NOT NULL AND published_by_id IS NOT NULL", name: "property_photos_publication_metadata_check"
  end

  create_table "rooms", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "building_id", null: false
    t.string "condition"
    t.datetime "created_at", null: false
    t.text "description"
    t.decimal "floor_area", precision: 10, scale: 2
    t.integer "floor_number"
    t.uuid "organization_id", null: false
    t.uuid "property_id", null: false
    t.string "room_name", null: false
    t.string "room_type", null: false
    t.string "status", default: "active", null: false
    t.uuid "unit_id", null: false
    t.datetime "updated_at", null: false
    t.index ["building_id"], name: "index_rooms_on_building_id"
    t.index ["organization_id", "building_id"], name: "index_rooms_on_organization_id_and_building_id"
    t.index ["organization_id", "property_id"], name: "index_rooms_on_organization_id_and_property_id"
    t.index ["organization_id", "unit_id"], name: "index_rooms_on_organization_id_and_unit_id"
    t.index ["organization_id"], name: "index_rooms_on_organization_id"
    t.index ["property_id"], name: "index_rooms_on_property_id"
    t.index ["status"], name: "index_rooms_on_status"
    t.index ["unit_id", "room_name"], name: "index_rooms_on_unit_id_and_room_name", unique: true
    t.index ["unit_id", "status"], name: "index_rooms_on_unit_id_and_status"
    t.index ["unit_id"], name: "index_rooms_on_unit_id"
    t.check_constraint "status::text = ANY (ARRAY['active'::character varying::text, 'inactive'::character varying::text, 'under_maintenance'::character varying::text])", name: "rooms_status_check"
  end

  create_table "service_categories", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", limit: 100, null: false
    t.text "description"
    t.uuid "parent_id"
    t.boolean "active", default: true, null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active", "position"], name: "index_service_categories_on_active_and_position"
    t.index ["parent_id"], name: "index_service_categories_on_parent_id"
    t.index ["slug"], name: "index_service_categories_on_slug", unique: true
    t.check_constraint "\"position\" >= 0", name: "service_categories_position_non_negative"
    t.check_constraint "slug::text ~ '^[a-z0-9]+(-[a-z0-9]+)*$'::text", name: "service_categories_slug_format"
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.string "concurrency_key", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.text "error"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "queue_name", null: false
    t.string "class_name", null: false
    t.text "arguments"
    t.integer "priority", default: 0, null: false
    t.string "active_job_id"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.string "queue_name", null: false
    t.datetime "created_at", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.bigint "supervisor_id"
    t.integer "pid", null: false
    t.string "hostname"
    t.text "metadata"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "task_key", null: false
    t.datetime "run_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.string "key", null: false
    t.string "schedule", null: false
    t.string "command", limit: 2048
    t.string "class_name"
    t.text "arguments"
    t.string "queue_name"
    t.integer "priority", default: 0
    t.boolean "static", default: true, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "scheduled_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.string "key", null: false
    t.integer "value", default: 1, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "tenant_invitations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "tenant_party_id", null: false
    t.uuid "property_id", null: false
    t.uuid "lease_id", null: false
    t.uuid "invited_by_id", null: false
    t.uuid "accepted_user_id"
    t.uuid "revoked_by_id"
    t.string "target_email", null: false
    t.string "token_digest", null: false
    t.string "status", default: "pending", null: false
    t.datetime "expires_at", null: false
    t.datetime "accepted_at"
    t.datetime "revoked_at"
    t.datetime "expired_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["accepted_user_id"], name: "index_tenant_invitations_on_accepted_user_id"
    t.index ["invited_by_id"], name: "index_tenant_invitations_on_invited_by_id"
    t.index ["lease_id"], name: "index_tenant_invitations_on_lease_id"
    t.index ["organization_id", "lease_id", "target_email"], name: "idx_tenant_invitations_pending_email", unique: true, where: "((status)::text = 'pending'::text)"
    t.index ["organization_id"], name: "index_tenant_invitations_on_organization_id"
    t.index ["property_id"], name: "index_tenant_invitations_on_property_id"
    t.index ["revoked_by_id"], name: "index_tenant_invitations_on_revoked_by_id"
    t.index ["tenant_party_id"], name: "index_tenant_invitations_on_tenant_party_id"
    t.index ["token_digest"], name: "index_tenant_invitations_on_token_digest", unique: true
    t.check_constraint "(accepted_at IS NULL) = (accepted_user_id IS NULL)", name: "tenant_invitations_acceptance_metadata_check"
    t.check_constraint "(revoked_at IS NULL) = (revoked_by_id IS NULL)", name: "tenant_invitations_revocation_metadata_check"
    t.check_constraint "(status::text <> 'accepted'::text OR accepted_at IS NOT NULL) AND (status::text <> 'revoked'::text OR revoked_at IS NOT NULL) AND (status::text <> 'expired'::text OR expired_at IS NOT NULL)", name: "tenant_invitations_status_metadata_check"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'accepted'::character varying::text, 'revoked'::character varying::text, 'expired'::character varying::text])", name: "tenant_invitations_status_check"
  end

  create_table "tenant_notifications", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "tenant_profile_id", null: false
    t.uuid "lease_id"
    t.uuid "lease_renewal_proposal_id"
    t.uuid "lease_extension_request_id"
    t.uuid "maintenance_request_update_id"
    t.string "notification_type", null: false
    t.string "title", null: false
    t.text "body", null: false
    t.datetime "read_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "email_delivery_status", default: "not_requested", null: false
    t.datetime "email_delivered_at"
    t.text "email_delivery_error"
    t.index ["lease_extension_request_id"], name: "index_tenant_notifications_on_lease_extension_request_id"
    t.index ["lease_id"], name: "index_tenant_notifications_on_lease_id"
    t.index ["lease_renewal_proposal_id"], name: "index_tenant_notifications_on_lease_renewal_proposal_id"
    t.index ["maintenance_request_update_id"], name: "index_tenant_notifications_on_maintenance_request_update_id"
    t.index ["organization_id", "tenant_profile_id", "created_at"], name: "idx_tenant_notifications_profile"
    t.index ["organization_id"], name: "index_tenant_notifications_on_organization_id"
    t.index ["tenant_profile_id"], name: "index_tenant_notifications_on_tenant_profile_id"
    t.check_constraint "email_delivery_status::text = ANY (ARRAY['not_requested'::character varying::text, 'pending'::character varying::text, 'delivered'::character varying::text, 'failed'::character varying::text, 'skipped'::character varying::text])", name: "tenant_notifications_email_delivery_status_check"
    t.check_constraint "notification_type::text = ANY (ARRAY['lease_expiring'::character varying::text, 'lease_renewal_proposal'::character varying::text, 'lease_extension_request'::character varying::text, 'maintenance_request_update'::character varying::text])", name: "tenant_notifications_type_check"
    t.check_constraint "num_nonnulls(lease_id, lease_renewal_proposal_id, lease_extension_request_id, maintenance_request_update_id) = 1", name: "tenant_notifications_single_source_check"
  end

  create_table "tenant_profiles", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "organization_id", null: false
    t.uuid "party_account_id", null: false
    t.string "tenant_reference"
    t.string "phone_number"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "tenant_reference"], name: "idx_tenant_profiles_org_reference", unique: true, where: "(tenant_reference IS NOT NULL)"
    t.index ["organization_id"], name: "index_tenant_profiles_on_organization_id"
    t.index ["party_account_id"], name: "index_tenant_profiles_on_party_account_id", unique: true
  end

  create_table "units", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "bathrooms", default: 0, null: false
    t.integer "bedrooms", default: 0, null: false
    t.uuid "building_id", null: false
    t.string "condition"
    t.datetime "created_at", null: false
    t.text "description"
    t.decimal "floor_area", precision: 12, scale: 2
    t.integer "floor_number"
    t.string "name"
    t.uuid "organization_id", null: false
    t.integer "parking_spaces", default: 0, null: false
    t.uuid "property_id", null: false
    t.string "status", default: "active", null: false
    t.string "unit_number"
    t.string "unit_subtype"
    t.string "unit_type"
    t.datetime "updated_at", null: false
    t.index ["building_id"], name: "index_units_on_building_id"
    t.index ["organization_id", "building_id"], name: "index_units_on_organization_id_and_building_id"
    t.index ["organization_id", "property_id"], name: "index_units_on_organization_id_and_property_id"
    t.index ["organization_id"], name: "index_units_on_organization_id"
    t.index ["property_id", "status"], name: "index_units_on_property_id_and_status"
    t.index ["property_id", "unit_number"], name: "index_units_on_property_id_and_unit_number", unique: true
    t.index ["property_id"], name: "index_units_on_property_id"
    t.index ["status"], name: "index_units_on_status"
    t.check_constraint "parking_spaces >= 0", name: "units_parking_spaces_non_negative"
    t.check_constraint "status::text = ANY (ARRAY['active'::character varying::text, 'inactive'::character varying::text, 'under_maintenance'::character varying::text])", name: "units_status_check"
    t.check_constraint "unit_type::text = ANY (ARRAY['residential'::character varying::text, 'commercial'::character varying::text, 'office'::character varying::text, 'retail'::character varying::text, 'industrial'::character varying::text, 'mixed_use'::character varying::text, 'other'::character varying::text])", name: "units_unit_type_check"
  end

  create_table "users", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.string "first_name", null: false
    t.string "last_name", null: false
    t.uuid "organization_id"
    t.string "password_digest"
    t.datetime "updated_at", null: false
    t.string "organization_role", default: "member", null: false
    t.datetime "email_verified_at"
    t.string "password_reset_token_digest"
    t.datetime "password_reset_sent_at"
    t.datetime "password_changed_at"
    t.string "email_verification_token_digest"
    t.datetime "email_verification_sent_at"
    t.index ["email_verification_token_digest"], name: "index_users_on_email_verification_token_digest", unique: true
    t.index ["organization_id", "email"], name: "index_users_on_organization_id_and_email", unique: true
    t.index ["organization_id"], name: "index_users_on_organization_id"
    t.index ["password_reset_token_digest"], name: "index_users_on_password_reset_token_digest", unique: true
    t.check_constraint "organization_role::text = ANY (ARRAY['member'::character varying::text, 'administrator'::character varying::text])", name: "users_organization_role_check"
  end

  create_table "vendor_account_closure_requests", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_business_id", null: false
    t.uuid "requested_by_id", null: false
    t.uuid "reviewed_by_id"
    t.uuid "withdrawn_by_id"
    t.string "status", default: "pending", null: false
    t.text "reason", null: false
    t.text "review_notes"
    t.datetime "reviewed_at"
    t.datetime "withdrawn_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["requested_by_id"], name: "index_vendor_account_closure_requests_on_requested_by_id"
    t.index ["reviewed_by_id"], name: "index_vendor_account_closure_requests_on_reviewed_by_id"
    t.index ["status", "created_at"], name: "idx_vendor_closure_requests_status_created"
    t.index ["vendor_business_id"], name: "idx_vendor_closure_requests_one_pending", unique: true, where: "((status)::text = 'pending'::text)"
    t.index ["withdrawn_by_id"], name: "index_vendor_account_closure_requests_on_withdrawn_by_id"
    t.check_constraint "length(btrim(reason)) >= 10", name: "vendor_account_closure_requests_reason_check"
    t.check_constraint "status::text <> 'rejected'::text OR review_notes IS NOT NULL AND length(btrim(review_notes)) >= 10", name: "vendor_account_closure_requests_rejection_notes_check"
    t.check_constraint "status::text = 'pending'::text AND reviewed_by_id IS NULL AND reviewed_at IS NULL AND withdrawn_by_id IS NULL AND withdrawn_at IS NULL OR (status::text = ANY (ARRAY['approved'::character varying::text, 'rejected'::character varying::text])) AND reviewed_by_id IS NOT NULL AND reviewed_at IS NOT NULL AND withdrawn_by_id IS NULL AND withdrawn_at IS NULL OR status::text = 'withdrawn'::text AND reviewed_by_id IS NULL AND reviewed_at IS NULL AND withdrawn_by_id IS NOT NULL AND withdrawn_at IS NOT NULL", name: "vendor_account_closure_requests_lifecycle_check"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'approved'::character varying::text, 'rejected'::character varying::text, 'withdrawn'::character varying::text])", name: "vendor_account_closure_requests_status_check"
  end

  create_table "vendor_appointment_notifications", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_appointment_id", null: false
    t.string "event_type", null: false
    t.string "recipient_type", null: false
    t.string "recipient_email", null: false
    t.string "recipient_name", null: false
    t.string "email_delivery_status", default: "pending", null: false
    t.datetime "email_delivered_at"
    t.text "email_delivery_error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "reminder_for"
    t.index ["vendor_appointment_id", "event_type", "recipient_email", "reminder_for"], name: "idx_vendor_appointment_reminders_unique", unique: true, where: "((event_type)::text = ANY (ARRAY[('reminder_24_hours'::character varying)::text, ('reminder_1_hour'::character varying)::text]))"
    t.index ["vendor_appointment_id", "event_type", "recipient_email"], name: "idx_vendor_appointment_notifications_reschedules"
    t.index ["vendor_appointment_id", "event_type", "recipient_email"], name: "idx_vendor_appointment_notifications_unique_status", unique: true, where: "((event_type)::text = ANY (ARRAY[('requested'::character varying)::text, ('confirmed'::character varying)::text, ('declined'::character varying)::text, ('cancelled'::character varying)::text]))"
    t.index ["vendor_appointment_id"], name: "idx_on_vendor_appointment_id_aa86b40c7e"
    t.check_constraint "email_delivery_status::text = ANY (ARRAY['pending'::character varying::text, 'delivered'::character varying::text, 'failed'::character varying::text, 'skipped'::character varying::text])", name: "vendor_appointment_notifications_delivery_status_check"
    t.check_constraint "event_type::text = ANY (ARRAY['requested'::character varying::text, 'confirmed'::character varying::text, 'declined'::character varying::text, 'cancelled'::character varying::text, 'reschedule_requested'::character varying::text, 'reschedule_accepted'::character varying::text, 'reschedule_declined'::character varying::text, 'reminder_24_hours'::character varying::text, 'reminder_1_hour'::character varying::text, 'customer_feedback_received'::character varying::text, 'vendor_feedback_responded'::character varying::text, 'customer_cancelled'::character varying::text])", name: "vendor_appointment_notifications_event_check"
    t.check_constraint "recipient_type::text = ANY (ARRAY['vendor'::character varying::text, 'customer'::character varying::text])", name: "vendor_appointment_notifications_recipient_type_check"
  end

  create_table "vendor_appointments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_business_id", null: false
    t.uuid "user_id"
    t.string "customer_name", limit: 120, null: false
    t.string "customer_email", limit: 254, null: false
    t.string "customer_phone", limit: 40, null: false
    t.string "subject", limit: 180, null: false
    t.text "message"
    t.datetime "starts_at", null: false
    t.integer "duration_minutes", default: 60, null: false
    t.string "status", default: "requested", null: false
    t.text "vendor_response"
    t.datetime "responded_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "reschedule_requested_starts_at"
    t.integer "reschedule_requested_duration_minutes"
    t.datetime "reschedule_requested_at"
    t.integer "customer_rating"
    t.text "customer_feedback"
    t.text "vendor_feedback_response"
    t.datetime "vendor_feedback_responded_at"
    t.text "cancellation_reason"
    t.string "cancellation_initiator"
    t.index ["user_id", "created_at"], name: "index_vendor_appointments_on_user_id_and_created_at"
    t.index ["user_id"], name: "index_vendor_appointments_on_user_id"
    t.index ["vendor_business_id", "starts_at", "status"], name: "idx_vendor_appointments_schedule"
    t.index ["vendor_business_id"], name: "index_vendor_appointments_on_vendor_business_id"
    t.check_constraint "(status::text = ANY (ARRAY['requested'::character varying::text, 'confirmed'::character varying::text])) AND responded_at IS NULL OR (status::text = ANY (ARRAY['declined'::character varying::text, 'cancelled'::character varying::text, 'completed'::character varying::text])) OR responded_at IS NOT NULL", name: "vendor_appointments_response_metadata_check"
    t.check_constraint "duration_minutes >= 15 AND duration_minutes <= 480", name: "vendor_appointments_duration_check"
    t.check_constraint "reschedule_requested_starts_at IS NULL AND reschedule_requested_duration_minutes IS NULL AND reschedule_requested_at IS NULL OR reschedule_requested_starts_at IS NOT NULL AND reschedule_requested_duration_minutes >= 15 AND reschedule_requested_duration_minutes <= 480 AND reschedule_requested_at IS NOT NULL", name: "vendor_appointments_reschedule_metadata_check"
    t.check_constraint "status::text = ANY (ARRAY['requested'::character varying::text, 'confirmed'::character varying::text, 'declined'::character varying::text, 'cancelled'::character varying::text, 'completed'::character varying::text])", name: "vendor_appointments_status_check"
  end

  create_table "vendor_availability_exceptions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_business_id", null: false
    t.date "exception_on", null: false
    t.boolean "available", default: false, null: false
    t.time "starts_at"
    t.time "ends_at"
    t.string "note", limit: 240
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["vendor_business_id", "exception_on"], name: "idx_vendor_availability_exceptions_unique_date", unique: true
    t.index ["vendor_business_id"], name: "index_vendor_availability_exceptions_on_vendor_business_id"
    t.check_constraint "available = false AND starts_at IS NULL AND ends_at IS NULL OR available = true AND starts_at IS NOT NULL AND ends_at IS NOT NULL AND starts_at < ends_at", name: "vendor_availability_exceptions_window_check"
  end

  create_table "vendor_availability_rules", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_business_id", null: false
    t.integer "weekday", null: false
    t.time "starts_at", null: false
    t.time "ends_at", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["vendor_business_id", "weekday", "active"], name: "idx_vendor_availability_rules_lookup"
    t.index ["vendor_business_id"], name: "index_vendor_availability_rules_on_vendor_business_id"
    t.check_constraint "starts_at < ends_at", name: "vendor_availability_rules_time_order_check"
    t.check_constraint "weekday >= 0 AND weekday <= 6", name: "vendor_availability_rules_weekday_check"
  end

  create_table "vendor_businesses", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "business_name", null: false
    t.string "legal_name"
    t.string "slug", limit: 150, null: false
    t.text "description"
    t.string "business_type", null: false
    t.string "registration_number"
    t.uuid "country_id", null: false
    t.uuid "registration_country_id"
    t.string "contact_email", null: false
    t.string "contact_phone", null: false
    t.string "website_url"
    t.string "status", default: "pending", null: false
    t.datetime "verified_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "time_zone", default: "Africa/Johannesburg", null: false
    t.datetime "closed_at"
    t.index ["country_id"], name: "index_vendor_businesses_on_country_id"
    t.index ["registration_country_id", "registration_number"], name: "idx_vendor_businesses_registration_identity", unique: true, where: "(registration_number IS NOT NULL)"
    t.index ["registration_country_id"], name: "index_vendor_businesses_on_registration_country_id"
    t.index ["slug"], name: "index_vendor_businesses_on_slug", unique: true
    t.check_constraint "(status::text = ANY (ARRAY['verified'::character varying::text, 'closed'::character varying::text])) AND verified_at IS NOT NULL OR (status::text <> ALL (ARRAY['verified'::character varying::text, 'closed'::character varying::text])) AND verified_at IS NULL", name: "vendor_businesses_verification_metadata_check"
    t.check_constraint "business_type::text = ANY (ARRAY['company'::character varying::text, 'sole_trader'::character varying::text, 'partnership'::character varying::text, 'informal'::character varying::text])", name: "vendor_businesses_business_type_check"
    t.check_constraint "registration_number IS NULL AND registration_country_id IS NULL OR registration_number IS NOT NULL AND registration_country_id IS NOT NULL", name: "vendor_businesses_registration_details_check"
    t.check_constraint "slug::text ~ '^[a-z0-9]+(-[a-z0-9]+)*$'::text", name: "vendor_businesses_slug_format"
    t.check_constraint "status::text = 'closed'::text AND closed_at IS NOT NULL OR status::text <> 'closed'::text AND closed_at IS NULL", name: "vendor_businesses_closure_metadata_check"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'verified'::character varying::text, 'rejected'::character varying::text, 'suspended'::character varying::text, 'closed'::character varying::text])", name: "vendor_businesses_status_check"
  end

  create_table "vendor_enquiries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_business_id", null: false
    t.uuid "service_category_id"
    t.uuid "organization_id"
    t.uuid "property_id"
    t.uuid "user_id"
    t.string "contact_name", null: false
    t.string "contact_email", null: false
    t.string "contact_phone", null: false
    t.string "subject", null: false
    t.text "message", null: false
    t.string "status", default: "new", null: false
    t.string "source", default: "marketplace", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id"], name: "index_vendor_enquiries_on_organization_id"
    t.index ["property_id"], name: "index_vendor_enquiries_on_property_id"
    t.index ["service_category_id"], name: "index_vendor_enquiries_on_service_category_id"
    t.index ["user_id", "created_at"], name: "index_vendor_enquiries_on_user_id_and_created_at"
    t.index ["user_id"], name: "index_vendor_enquiries_on_user_id"
    t.index ["vendor_business_id", "status", "created_at"], name: "idx_vendor_enquiries_vendor_status_created"
    t.index ["vendor_business_id"], name: "index_vendor_enquiries_on_vendor_business_id"
    t.check_constraint "property_id IS NULL OR organization_id IS NOT NULL", name: "vendor_enquiries_property_organization_check"
    t.check_constraint "source::text = ANY (ARRAY['marketplace'::character varying::text, 'property'::character varying::text, 'organization'::character varying::text])", name: "vendor_enquiries_source_check"
    t.check_constraint "status::text = ANY (ARRAY['new'::character varying::text, 'in_progress'::character varying::text, 'quoted'::character varying::text, 'won'::character varying::text, 'lost'::character varying::text, 'closed'::character varying::text])", name: "vendor_enquiries_status_check"
  end

  create_table "vendor_enquiry_notifications", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_enquiry_id", null: false
    t.uuid "vendor_membership_id", null: false
    t.string "email_delivery_status", default: "not_requested", null: false
    t.datetime "email_delivered_at"
    t.text "email_delivery_error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["vendor_enquiry_id", "vendor_membership_id"], name: "idx_vendor_enquiry_notifications_recipient", unique: true
    t.index ["vendor_enquiry_id"], name: "index_vendor_enquiry_notifications_on_vendor_enquiry_id"
    t.index ["vendor_membership_id", "created_at"], name: "idx_vendor_enquiry_notifications_membership"
    t.index ["vendor_membership_id"], name: "index_vendor_enquiry_notifications_on_vendor_membership_id"
    t.check_constraint "email_delivery_status::text = ANY (ARRAY['not_requested'::character varying::text, 'pending'::character varying::text, 'delivered'::character varying::text, 'failed'::character varying::text, 'skipped'::character varying::text])", name: "vendor_enquiry_notifications_delivery_status_check"
  end

  create_table "vendor_memberships", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_business_id", null: false
    t.uuid "user_id", null: false
    t.uuid "added_by_id"
    t.string "role", null: false
    t.string "status", default: "active", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "email_enquiry_notifications", default: true, null: false
    t.boolean "email_appointment_notifications", default: true, null: false
    t.index ["added_by_id"], name: "index_vendor_memberships_on_added_by_id"
    t.index ["user_id", "status"], name: "idx_vendor_memberships_user_status"
    t.index ["user_id"], name: "index_vendor_memberships_on_user_id"
    t.index ["vendor_business_id", "status", "role"], name: "idx_vendor_memberships_business_status_role"
    t.index ["vendor_business_id", "user_id"], name: "idx_vendor_memberships_business_user", unique: true
    t.index ["vendor_business_id"], name: "index_vendor_memberships_on_vendor_business_id"
    t.check_constraint "role::text = ANY (ARRAY['owner'::character varying::text, 'manager'::character varying::text, 'staff'::character varying::text])", name: "vendor_memberships_role_check"
    t.check_constraint "status::text = ANY (ARRAY['active'::character varying::text, 'suspended'::character varying::text, 'revoked'::character varying::text])", name: "vendor_memberships_status_check"
  end

  create_table "vendor_portfolio_items", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_business_id", null: false
    t.uuid "service_category_id"
    t.string "title", limit: 160, null: false
    t.text "description"
    t.date "completed_on"
    t.integer "position", default: 0, null: false
    t.datetime "published_at"
    t.uuid "published_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["published_by_id"], name: "index_vendor_portfolio_items_on_published_by_id"
    t.index ["service_category_id"], name: "index_vendor_portfolio_items_on_service_category_id"
    t.index ["vendor_business_id", "position", "created_at"], name: "idx_vendor_portfolio_items_order"
    t.index ["vendor_business_id"], name: "index_vendor_portfolio_items_on_vendor_business_id"
    t.check_constraint "\"position\" >= 0", name: "vendor_portfolio_items_position_nonnegative"
    t.check_constraint "published_at IS NULL AND published_by_id IS NULL OR published_at IS NOT NULL AND published_by_id IS NOT NULL", name: "vendor_portfolio_items_publication_metadata"
  end

  create_table "vendor_quotes", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_enquiry_id", null: false
    t.uuid "vendor_membership_id", null: false
    t.uuid "currency_id", null: false
    t.integer "amount_minor_units", null: false
    t.text "description", null: false
    t.text "terms"
    t.string "status", default: "draft", null: false
    t.datetime "expires_at"
    t.datetime "sent_at"
    t.datetime "responded_at"
    t.text "response_note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["currency_id"], name: "index_vendor_quotes_on_currency_id"
    t.index ["vendor_enquiry_id", "created_at"], name: "index_vendor_quotes_on_vendor_enquiry_id_and_created_at"
    t.index ["vendor_enquiry_id"], name: "index_vendor_quotes_on_vendor_enquiry_id"
    t.index ["vendor_membership_id", "status"], name: "index_vendor_quotes_on_vendor_membership_id_and_status"
    t.index ["vendor_membership_id"], name: "index_vendor_quotes_on_vendor_membership_id"
    t.check_constraint "(status::text = ANY (ARRAY['accepted'::character varying::text, 'rejected'::character varying::text])) AND responded_at IS NOT NULL OR (status::text <> ALL (ARRAY['accepted'::character varying::text, 'rejected'::character varying::text])) AND responded_at IS NULL", name: "vendor_quotes_response_metadata_check"
    t.check_constraint "amount_minor_units > 0", name: "vendor_quotes_amount_positive"
    t.check_constraint "status::text = 'draft'::text AND sent_at IS NULL OR status::text <> 'draft'::text AND sent_at IS NOT NULL", name: "vendor_quotes_sent_metadata_check"
    t.check_constraint "status::text = ANY (ARRAY['draft'::character varying::text, 'sent'::character varying::text, 'accepted'::character varying::text, 'rejected'::character varying::text, 'expired'::character varying::text, 'withdrawn'::character varying::text])", name: "vendor_quotes_status_check"
  end

  create_table "vendor_reviews", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_work_order_id", null: false
    t.uuid "vendor_business_id", null: false
    t.uuid "user_id", null: false
    t.integer "rating", null: false
    t.text "comment"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_vendor_reviews_on_user_id"
    t.index ["vendor_business_id", "created_at"], name: "index_vendor_reviews_on_vendor_business_id_and_created_at"
    t.index ["vendor_business_id"], name: "index_vendor_reviews_on_vendor_business_id"
    t.index ["vendor_work_order_id"], name: "index_vendor_reviews_on_vendor_work_order_id", unique: true
    t.check_constraint "char_length(comment) <= 2000", name: "vendor_reviews_comment_length_check"
    t.check_constraint "rating >= 1 AND rating <= 5", name: "vendor_reviews_rating_check"
  end

  create_table "vendor_service_areas", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_business_id", null: false
    t.uuid "country_id", null: false
    t.string "region"
    t.string "city"
    t.string "suburb"
    t.string "postal_code"
    t.decimal "coverage_radius_km", precision: 8, scale: 2
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "latitude", precision: 10, scale: 7
    t.decimal "longitude", precision: 10, scale: 7
    t.index "vendor_business_id, country_id, lower((COALESCE(region, ''::character varying))::text), lower((COALESCE(city, ''::character varying))::text), lower((COALESCE(suburb, ''::character varying))::text), lower((COALESCE(postal_code, ''::character varying))::text)", name: "idx_vendor_service_areas_unique_location", unique: true
    t.index ["country_id", "region", "city"], name: "idx_vendor_service_areas_geographic_lookup"
    t.index ["country_id"], name: "index_vendor_service_areas_on_country_id"
    t.index ["vendor_business_id"], name: "index_vendor_service_areas_on_vendor_business_id"
    t.check_constraint "coverage_radius_km IS NULL OR coverage_radius_km > 0::numeric", name: "vendor_service_areas_positive_radius_check"
    t.check_constraint "latitude IS NULL AND longitude IS NULL OR latitude IS NOT NULL AND longitude IS NOT NULL", name: "vendor_service_areas_coordinate_pair_check"
    t.check_constraint "latitude IS NULL OR latitude >= '-90'::integer::numeric AND latitude <= 90::numeric", name: "vendor_service_areas_latitude_range_check"
    t.check_constraint "longitude IS NULL OR longitude >= '-180'::integer::numeric AND longitude <= 180::numeric", name: "vendor_service_areas_longitude_range_check"
  end

  create_table "vendor_service_categories", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_business_id", null: false
    t.uuid "service_category_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["service_category_id", "vendor_business_id"], name: "idx_vendor_service_categories_category_vendor"
    t.index ["service_category_id"], name: "index_vendor_service_categories_on_service_category_id"
    t.index ["vendor_business_id", "service_category_id"], name: "idx_vendor_service_categories_unique_pair", unique: true
    t.index ["vendor_business_id"], name: "index_vendor_service_categories_on_vendor_business_id"
  end

  create_table "vendor_team_activity_events", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_business_id", null: false
    t.uuid "actor_id"
    t.string "event_type", null: false
    t.string "subject_type", null: false
    t.uuid "subject_id", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "occurred_at", null: false
    t.index ["actor_id"], name: "index_vendor_team_activity_events_on_actor_id"
    t.index ["subject_type", "subject_id"], name: "idx_vendor_team_activity_subject"
    t.index ["vendor_business_id", "occurred_at", "id"], name: "idx_vendor_team_activity_business_time"
    t.index ["vendor_business_id"], name: "index_vendor_team_activity_events_on_vendor_business_id"
    t.check_constraint "event_type::text = ANY (ARRAY['member_added'::character varying::text, 'member_reactivated'::character varying::text, 'member_role_changed'::character varying::text, 'member_access_revoked'::character varying::text, 'invitation_sent'::character varying::text, 'invitation_resent'::character varying::text, 'invitation_revoked'::character varying::text, 'invitation_accepted'::character varying::text, 'invitation_expired'::character varying::text])", name: "vendor_team_activity_event_type_check"
  end

  create_table "vendor_team_invitations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_business_id", null: false
    t.uuid "invited_by_id", null: false
    t.uuid "accepted_user_id"
    t.uuid "revoked_by_id"
    t.string "email", null: false
    t.string "role", null: false
    t.string "token_digest", null: false
    t.string "status", default: "pending", null: false
    t.datetime "expires_at", null: false
    t.datetime "accepted_at"
    t.datetime "revoked_at"
    t.datetime "expired_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["accepted_user_id"], name: "index_vendor_team_invitations_on_accepted_user_id"
    t.index ["invited_by_id"], name: "index_vendor_team_invitations_on_invited_by_id"
    t.index ["revoked_by_id"], name: "index_vendor_team_invitations_on_revoked_by_id"
    t.index ["token_digest"], name: "index_vendor_team_invitations_on_token_digest", unique: true
    t.index ["vendor_business_id", "email"], name: "idx_vendor_team_invitations_pending_email", unique: true, where: "((status)::text = 'pending'::text)"
    t.index ["vendor_business_id"], name: "index_vendor_team_invitations_on_vendor_business_id"
    t.check_constraint "role::text = ANY (ARRAY['manager'::character varying::text, 'staff'::character varying::text])", name: "vendor_team_invitations_role_check"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'accepted'::character varying::text, 'revoked'::character varying::text, 'expired'::character varying::text])", name: "vendor_team_invitations_status_check"
  end

  create_table "vendor_verification_applications", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_business_id", null: false
    t.uuid "submitted_by_id"
    t.string "status", default: "draft", null: false
    t.jsonb "profile_snapshot", default: {}, null: false
    t.datetime "submitted_at"
    t.datetime "decided_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["status", "created_at"], name: "idx_vendor_verification_applications_status_created"
    t.index ["submitted_by_id"], name: "index_vendor_verification_applications_on_submitted_by_id"
    t.index ["vendor_business_id"], name: "idx_vendor_verification_one_active_application", unique: true, where: "((status)::text = ANY ((ARRAY['draft'::character varying, 'submitted'::character varying])::text[]))"
    t.check_constraint "status::text = 'draft'::text AND submitted_at IS NULL AND decided_at IS NULL OR status::text = 'submitted'::text AND submitted_at IS NOT NULL AND decided_at IS NULL OR (status::text = ANY (ARRAY['approved'::character varying, 'rejected'::character varying]::text[])) AND submitted_at IS NOT NULL AND decided_at IS NOT NULL", name: "vendor_verification_applications_lifecycle_check"
    t.check_constraint "status::text = ANY (ARRAY['draft'::character varying, 'submitted'::character varying, 'approved'::character varying, 'rejected'::character varying]::text[])", name: "vendor_verification_applications_status_check"
  end

  create_table "vendor_verification_documents", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_verification_application_id", null: false
    t.uuid "uploaded_by_id", null: false
    t.string "document_type", null: false
    t.string "storage_provider", default: "cloudinary", null: false
    t.string "asset_public_id", null: false
    t.string "asset_id", null: false
    t.string "resource_type", null: false
    t.string "original_filename", null: false
    t.string "content_type", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "scan_status", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["asset_id"], name: "index_vendor_verification_documents_on_asset_id", unique: true
    t.index ["asset_public_id"], name: "index_vendor_verification_documents_on_asset_public_id", unique: true
    t.index ["uploaded_by_id"], name: "index_vendor_verification_documents_on_uploaded_by_id"
    t.index ["vendor_verification_application_id"], name: "idx_vendor_verification_documents_application"
    t.check_constraint "byte_size > 0 AND byte_size <= 15728640", name: "vendor_verification_documents_byte_size_check"
    t.check_constraint "content_type::text = ANY (ARRAY['application/pdf'::character varying, 'image/jpeg'::character varying, 'image/png'::character varying]::text[])", name: "vendor_verification_documents_content_type_check"
    t.check_constraint "resource_type::text = ANY (ARRAY['image'::character varying, 'raw'::character varying]::text[])", name: "vendor_verification_documents_resource_type_check"
    t.check_constraint "scan_status::text = ANY (ARRAY['pending'::character varying, 'clean'::character varying, 'rejected'::character varying]::text[])", name: "vendor_verification_documents_scan_status_check"
    t.check_constraint "storage_provider::text = 'cloudinary'::text", name: "vendor_verification_documents_storage_provider_check"
  end

  create_table "vendor_verification_reviews", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_verification_application_id", null: false
    t.uuid "reviewed_by_id", null: false
    t.string "decision", null: false
    t.text "notes"
    t.datetime "reviewed_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["reviewed_by_id"], name: "index_vendor_verification_reviews_on_reviewed_by_id"
    t.index ["vendor_verification_application_id"], name: "idx_vendor_verification_reviews_one_decision", unique: true
    t.check_constraint "decision::text <> 'rejected'::text OR notes IS NOT NULL AND length(btrim(notes)) >= 10", name: "vendor_verification_reviews_rejection_notes_check"
    t.check_constraint "decision::text = ANY (ARRAY['approved'::character varying, 'rejected'::character varying]::text[])", name: "vendor_verification_reviews_decision_check"
  end

  create_table "vendor_work_order_customer_responses", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_work_order_id", null: false
    t.uuid "user_id", null: false
    t.string "response_type", null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_vendor_work_order_customer_responses_on_user_id"
    t.index ["vendor_work_order_id", "created_at"], name: "index_work_order_customer_responses_on_order_and_created"
    t.index ["vendor_work_order_id"], name: "idx_on_vendor_work_order_id_7c9260c4eb"
    t.check_constraint "response_type::text = ANY (ARRAY['confirmed'::character varying::text, 'issue_reported'::character varying::text])", name: "vendor_work_order_customer_responses_type_check"
  end

  create_table "vendor_work_orders", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vendor_quote_id", null: false
    t.uuid "vendor_enquiry_id", null: false
    t.uuid "vendor_business_id", null: false
    t.uuid "vendor_membership_id", null: false
    t.string "status", default: "scheduled", null: false
    t.datetime "scheduled_for"
    t.datetime "started_at"
    t.datetime "completed_at"
    t.datetime "cancelled_at"
    t.text "completion_note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["vendor_business_id", "status", "created_at"], name: "idx_on_vendor_business_id_status_created_at_7d191ba108"
    t.index ["vendor_business_id"], name: "index_vendor_work_orders_on_vendor_business_id"
    t.index ["vendor_enquiry_id"], name: "index_vendor_work_orders_on_vendor_enquiry_id"
    t.index ["vendor_membership_id"], name: "index_vendor_work_orders_on_vendor_membership_id"
    t.index ["vendor_quote_id"], name: "index_vendor_work_orders_on_vendor_quote_id", unique: true
    t.check_constraint "status::text = 'cancelled'::text AND cancelled_at IS NOT NULL OR status::text <> 'cancelled'::text AND cancelled_at IS NULL", name: "vendor_work_orders_cancelled_metadata_check"
    t.check_constraint "status::text = 'completed'::text AND completed_at IS NOT NULL OR status::text <> 'completed'::text AND completed_at IS NULL", name: "vendor_work_orders_completed_metadata_check"
    t.check_constraint "status::text = 'in_progress'::text AND started_at IS NOT NULL OR status::text <> 'in_progress'::text AND started_at IS NULL", name: "vendor_work_orders_started_metadata_check"
    t.check_constraint "status::text = ANY (ARRAY['scheduled'::character varying::text, 'in_progress'::character varying::text, 'completed'::character varying::text, 'cancelled'::character varying::text])", name: "vendor_work_orders_status_check"
  end

  add_foreign_key "access_token_revocations", "users"
  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "audit_logs", "organizations"
  add_foreign_key "audit_logs", "users", column: "actor_id"
  add_foreign_key "buildings", "organizations"
  add_foreign_key "buildings", "properties"
  add_foreign_key "countries", "currencies", column: "default_currency_id"
  add_foreign_key "country_currencies", "countries"
  add_foreign_key "country_currencies", "currencies"
  add_foreign_key "customer_saved_vendors", "users", on_delete: :restrict
  add_foreign_key "customer_saved_vendors", "vendor_businesses", on_delete: :restrict
  add_foreign_key "damage_assessments", "inspection_items"
  add_foreign_key "damage_assessments", "inspections"
  add_foreign_key "damage_assessments", "organizations"
  add_foreign_key "damage_assessments", "properties"
  add_foreign_key "damage_assessments", "users", column: "assessed_by_id"
  add_foreign_key "documents", "maintenance_financial_entries"
  add_foreign_key "documents", "maintenance_requests"
  add_foreign_key "documents", "organizations"
  add_foreign_key "documents", "property_ownerships"
  add_foreign_key "documents", "users", column: "published_by_id"
  add_foreign_key "documents", "users", column: "uploaded_by_id"
  add_foreign_key "inspection_amendments", "inspection_items"
  add_foreign_key "inspection_amendments", "inspections"
  add_foreign_key "inspection_amendments", "organizations"
  add_foreign_key "inspection_amendments", "users", column: "amended_by_id"
  add_foreign_key "inspection_items", "inspection_rooms"
  add_foreign_key "inspection_items", "inspections"
  add_foreign_key "inspection_items", "organizations"
  add_foreign_key "inspection_items", "property_items", on_delete: :nullify
  add_foreign_key "inspection_photos", "inspection_items"
  add_foreign_key "inspection_photos", "inspection_rooms"
  add_foreign_key "inspection_photos", "inspections"
  add_foreign_key "inspection_photos", "organizations"
  add_foreign_key "inspection_rooms", "inspections"
  add_foreign_key "inspection_rooms", "organizations"
  add_foreign_key "inspection_rooms", "rooms"
  add_foreign_key "inspections", "organizations"
  add_foreign_key "inspections", "properties"
  add_foreign_key "inspections", "users", column: "inspector_id"
  add_foreign_key "item_types", "organizations"
  add_foreign_key "lease_extension_requests", "lease_renewal_proposals"
  add_foreign_key "lease_extension_requests", "leases"
  add_foreign_key "lease_extension_requests", "organizations"
  add_foreign_key "lease_extension_requests", "tenant_profiles"
  add_foreign_key "lease_extension_requests", "users", column: "requested_by_id"
  add_foreign_key "lease_extension_requests", "users", column: "responded_by_id"
  add_foreign_key "lease_renewal_proposals", "documents"
  add_foreign_key "lease_renewal_proposals", "leases"
  add_foreign_key "lease_renewal_proposals", "leases", column: "resulting_lease_id"
  add_foreign_key "lease_renewal_proposals", "organizations"
  add_foreign_key "lease_renewal_proposals", "users", column: "created_by_id"
  add_foreign_key "lease_renewal_proposals", "users", column: "responded_by_id"
  add_foreign_key "leases", "leases", column: "previous_lease_id"
  add_foreign_key "leases", "organizations"
  add_foreign_key "leases", "parties", column: "tenant_id"
  add_foreign_key "leases", "properties"
  add_foreign_key "leases", "units"
  add_foreign_key "linkwa_checkouts", "organization_subscriptions"
  add_foreign_key "linkwa_payments", "linkwa_checkouts"
  add_foreign_key "linkwa_payments", "organization_subscriptions"
  add_foreign_key "maintenance_cost_allocations", "leases"
  add_foreign_key "maintenance_cost_allocations", "maintenance_requests"
  add_foreign_key "maintenance_cost_allocations", "organizations"
  add_foreign_key "maintenance_cost_allocations", "parties"
  add_foreign_key "maintenance_cost_allocations", "property_ownerships"
  add_foreign_key "maintenance_cost_allocations", "users", column: "approved_by_id"
  add_foreign_key "maintenance_financial_entries", "maintenance_financial_entries", column: "invoice_id"
  add_foreign_key "maintenance_financial_entries", "maintenance_requests"
  add_foreign_key "maintenance_financial_entries", "organizations"
  add_foreign_key "maintenance_financial_entries", "parties"
  add_foreign_key "maintenance_financial_entries", "users", column: "decision_by_id"
  add_foreign_key "maintenance_financial_entries", "users", column: "recorded_by_id"
  add_foreign_key "maintenance_request_updates", "maintenance_requests"
  add_foreign_key "maintenance_request_updates", "organizations"
  add_foreign_key "maintenance_request_updates", "users", column: "author_id"
  add_foreign_key "maintenance_request_updates", "users", column: "published_by_id"
  add_foreign_key "maintenance_requests", "damage_assessments", column: "source_damage_assessment_id"
  add_foreign_key "maintenance_requests", "inspection_items", column: "source_inspection_item_id"
  add_foreign_key "maintenance_requests", "inspections", column: "source_inspection_id"
  add_foreign_key "maintenance_requests", "leases"
  add_foreign_key "maintenance_requests", "maintenance_schedules"
  add_foreign_key "maintenance_requests", "organizations"
  add_foreign_key "maintenance_requests", "parties", column: "contractor_id"
  add_foreign_key "maintenance_requests", "properties"
  add_foreign_key "maintenance_requests", "rooms"
  add_foreign_key "maintenance_requests", "units"
  add_foreign_key "maintenance_requests", "users", column: "approved_by_id"
  add_foreign_key "maintenance_requests", "users", column: "assigned_to_id"
  add_foreign_key "maintenance_requests", "users", column: "closed_by_id"
  add_foreign_key "maintenance_requests", "users", column: "rejected_by_id"
  add_foreign_key "maintenance_requests", "users", column: "reported_by_id"
  add_foreign_key "maintenance_requests", "users", column: "responsibility_reviewed_by_id"
  add_foreign_key "maintenance_requests", "users", column: "verified_by_id"
  add_foreign_key "maintenance_schedules", "organizations"
  add_foreign_key "maintenance_schedules", "parties", column: "contractor_id"
  add_foreign_key "maintenance_schedules", "properties"
  add_foreign_key "maintenance_schedules", "rooms"
  add_foreign_key "maintenance_schedules", "units"
  add_foreign_key "maintenance_schedules", "users", column: "assigned_to_id"
  add_foreign_key "maintenance_schedules", "users", column: "created_by_id"
  add_foreign_key "organization_memberships", "organizations"
  add_foreign_key "organization_memberships", "users"
  add_foreign_key "organization_subscriptions", "organizations"
  add_foreign_key "organization_vendor_relationships", "organizations", on_delete: :restrict
  add_foreign_key "organization_vendor_relationships", "users", column: "created_by_id", on_delete: :restrict
  add_foreign_key "organization_vendor_relationships", "vendor_businesses", on_delete: :restrict
  add_foreign_key "parties", "organizations"
  add_foreign_key "party_accounts", "organizations"
  add_foreign_key "party_accounts", "parties"
  add_foreign_key "party_accounts", "users"
  add_foreign_key "party_accounts", "users", column: "revoked_by_id"
  add_foreign_key "party_accounts", "users", column: "verified_by_id"
  add_foreign_key "platform_administrator_grants", "users"
  add_foreign_key "platform_administrator_grants", "users", column: "granted_by_id"
  add_foreign_key "platform_administrator_grants", "users", column: "revoked_by_id"
  add_foreign_key "properties", "organizations"
  add_foreign_key "property_assignments", "organizations"
  add_foreign_key "property_assignments", "properties"
  add_foreign_key "property_assignments", "users"
  add_foreign_key "property_items", "buildings"
  add_foreign_key "property_items", "item_types"
  add_foreign_key "property_items", "organizations"
  add_foreign_key "property_items", "properties"
  add_foreign_key "property_items", "rooms"
  add_foreign_key "property_items", "units"
  add_foreign_key "property_ownerships", "organizations"
  add_foreign_key "property_ownerships", "parties"
  add_foreign_key "property_ownerships", "properties"
  add_foreign_key "property_ownerships", "users", column: "verified_by_id"
  add_foreign_key "property_photos", "organizations"
  add_foreign_key "property_photos", "properties"
  add_foreign_key "property_photos", "users", column: "published_by_id"
  add_foreign_key "property_photos", "users", column: "uploaded_by_id"
  add_foreign_key "rooms", "buildings"
  add_foreign_key "rooms", "organizations"
  add_foreign_key "rooms", "properties"
  add_foreign_key "rooms", "units"
  add_foreign_key "service_categories", "service_categories", column: "parent_id", on_delete: :restrict
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "tenant_invitations", "leases"
  add_foreign_key "tenant_invitations", "organizations"
  add_foreign_key "tenant_invitations", "parties", column: "tenant_party_id"
  add_foreign_key "tenant_invitations", "properties"
  add_foreign_key "tenant_invitations", "users", column: "accepted_user_id"
  add_foreign_key "tenant_invitations", "users", column: "invited_by_id"
  add_foreign_key "tenant_invitations", "users", column: "revoked_by_id"
  add_foreign_key "tenant_notifications", "lease_extension_requests"
  add_foreign_key "tenant_notifications", "lease_renewal_proposals"
  add_foreign_key "tenant_notifications", "leases"
  add_foreign_key "tenant_notifications", "maintenance_request_updates"
  add_foreign_key "tenant_notifications", "organizations"
  add_foreign_key "tenant_notifications", "tenant_profiles"
  add_foreign_key "tenant_profiles", "organizations"
  add_foreign_key "tenant_profiles", "party_accounts"
  add_foreign_key "units", "buildings"
  add_foreign_key "units", "organizations"
  add_foreign_key "units", "properties"
  add_foreign_key "users", "organizations"
  add_foreign_key "vendor_account_closure_requests", "users", column: "requested_by_id", on_delete: :restrict
  add_foreign_key "vendor_account_closure_requests", "users", column: "reviewed_by_id", on_delete: :restrict
  add_foreign_key "vendor_account_closure_requests", "users", column: "withdrawn_by_id", on_delete: :restrict
  add_foreign_key "vendor_account_closure_requests", "vendor_businesses", on_delete: :restrict
  add_foreign_key "vendor_appointment_notifications", "vendor_appointments", on_delete: :restrict
  add_foreign_key "vendor_appointments", "users", on_delete: :nullify
  add_foreign_key "vendor_appointments", "vendor_businesses", on_delete: :restrict
  add_foreign_key "vendor_availability_exceptions", "vendor_businesses", on_delete: :cascade
  add_foreign_key "vendor_availability_rules", "vendor_businesses", on_delete: :cascade
  add_foreign_key "vendor_businesses", "countries", column: "registration_country_id", on_delete: :restrict
  add_foreign_key "vendor_businesses", "countries", on_delete: :restrict
  add_foreign_key "vendor_enquiries", "organizations", on_delete: :restrict
  add_foreign_key "vendor_enquiries", "properties", on_delete: :restrict
  add_foreign_key "vendor_enquiries", "service_categories", on_delete: :restrict
  add_foreign_key "vendor_enquiries", "users", on_delete: :restrict
  add_foreign_key "vendor_enquiries", "vendor_businesses", on_delete: :restrict
  add_foreign_key "vendor_enquiry_notifications", "vendor_enquiries", on_delete: :restrict
  add_foreign_key "vendor_enquiry_notifications", "vendor_memberships", on_delete: :restrict
  add_foreign_key "vendor_memberships", "users", column: "added_by_id", on_delete: :restrict
  add_foreign_key "vendor_memberships", "users", on_delete: :restrict
  add_foreign_key "vendor_memberships", "vendor_businesses", on_delete: :restrict
  add_foreign_key "vendor_portfolio_items", "service_categories", on_delete: :nullify
  add_foreign_key "vendor_portfolio_items", "users", column: "published_by_id", on_delete: :nullify
  add_foreign_key "vendor_portfolio_items", "vendor_businesses", on_delete: :cascade
  add_foreign_key "vendor_quotes", "currencies", on_delete: :restrict
  add_foreign_key "vendor_quotes", "vendor_enquiries", on_delete: :restrict
  add_foreign_key "vendor_quotes", "vendor_memberships", on_delete: :restrict
  add_foreign_key "vendor_reviews", "users", on_delete: :restrict
  add_foreign_key "vendor_reviews", "vendor_businesses", on_delete: :restrict
  add_foreign_key "vendor_reviews", "vendor_work_orders", on_delete: :restrict
  add_foreign_key "vendor_service_areas", "countries", on_delete: :restrict
  add_foreign_key "vendor_service_areas", "vendor_businesses", on_delete: :restrict
  add_foreign_key "vendor_service_categories", "service_categories", on_delete: :restrict
  add_foreign_key "vendor_service_categories", "vendor_businesses", on_delete: :restrict
  add_foreign_key "vendor_team_activity_events", "users", column: "actor_id", on_delete: :nullify
  add_foreign_key "vendor_team_activity_events", "vendor_businesses", on_delete: :restrict
  add_foreign_key "vendor_team_invitations", "users", column: "accepted_user_id", on_delete: :restrict
  add_foreign_key "vendor_team_invitations", "users", column: "invited_by_id", on_delete: :restrict
  add_foreign_key "vendor_team_invitations", "users", column: "revoked_by_id", on_delete: :restrict
  add_foreign_key "vendor_team_invitations", "vendor_businesses", on_delete: :restrict
  add_foreign_key "vendor_verification_applications", "users", column: "submitted_by_id", on_delete: :restrict
  add_foreign_key "vendor_verification_applications", "vendor_businesses", on_delete: :restrict
  add_foreign_key "vendor_verification_documents", "users", column: "uploaded_by_id", on_delete: :restrict
  add_foreign_key "vendor_verification_documents", "vendor_verification_applications", on_delete: :restrict
  add_foreign_key "vendor_verification_reviews", "users", column: "reviewed_by_id", on_delete: :restrict
  add_foreign_key "vendor_verification_reviews", "vendor_verification_applications", on_delete: :restrict
  add_foreign_key "vendor_work_order_customer_responses", "users", on_delete: :restrict
  add_foreign_key "vendor_work_order_customer_responses", "vendor_work_orders", on_delete: :restrict
  add_foreign_key "vendor_work_orders", "vendor_businesses", on_delete: :restrict
  add_foreign_key "vendor_work_orders", "vendor_enquiries", on_delete: :restrict
  add_foreign_key "vendor_work_orders", "vendor_memberships", on_delete: :restrict
  add_foreign_key "vendor_work_orders", "vendor_quotes", on_delete: :restrict
end
