Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  namespace :api do
    namespace :v1 do
      post "login", to: "sessions#create"
      post "registrations", to: "registrations#create"
      namespace :marketplace do
        post "vendor/login", to: "vendor_sessions#create"
        post "vendor/registrations", to: "vendor_registrations#create"
        get "vendor/onboarding", to: "vendor_onboarding#show"
        resources :service_categories, only: :index
        resources :vendors, only: %i[index show]
        get "vendor_businesses/mine", to: "vendors#mine"
        patch "vendor_businesses/:vendor_business_id/notification_preferences", to: "vendor_notification_preferences#update"
        get "vendor_businesses/:vendor_business_id/closure_request", to: "vendor_account_closure_requests#show"
        post "vendor_businesses/:vendor_business_id/closure_request", to: "vendor_account_closure_requests#create"
        post "vendor_businesses/:vendor_business_id/closure_request/:id/withdraw", to: "vendor_account_closure_requests#withdraw"
        get "vendor_businesses/:vendor_business_id/team", to: "vendor_team_memberships#index"
        post "vendor_businesses/:vendor_business_id/team", to: "vendor_team_memberships#create"
        patch "vendor_businesses/:vendor_business_id/team/:id", to: "vendor_team_memberships#update"
        delete "vendor_businesses/:vendor_business_id/team/:id", to: "vendor_team_memberships#destroy"
        get "vendor_businesses/:vendor_business_id/team_activity", to: "vendor_team_activity#index"
        get "vendor_businesses/:vendor_business_id/team_activity/export", to: "vendor_team_activity#export_csv"
        get "vendor_businesses/:vendor_business_id/team_invitations", to: "vendor_team_invitations#index"
        post "vendor_businesses/:vendor_business_id/team_invitations", to: "vendor_team_invitations#create"
        post "vendor_businesses/:vendor_business_id/team_invitations/:id/resend", to: "vendor_team_invitations#resend"
        delete "vendor_businesses/:vendor_business_id/team_invitations/:id", to: "vendor_team_invitations#destroy"
        post "vendor/team_invitations/accept", to: "vendor_team_invitations#accept"
        get "vendor_businesses/:vendor_business_id/profile", to: "vendor_business_profiles#show"
        patch "vendor_businesses/:vendor_business_id/profile", to: "vendor_business_profiles#update"
        get "vendor_businesses/:vendor_business_id/verification", to: "vendor_verifications#show"
        post "vendor_businesses/:vendor_business_id/verification/submit", to: "vendor_verifications#submit"
        post "vendor_businesses/:vendor_business_id/verification/documents", to: "vendor_verifications#create_document"
        delete "vendor_businesses/:vendor_business_id/verification/applications/:application_id/documents/:id", to: "vendor_verifications#destroy_document"
        get "vendor_businesses/:vendor_business_id/verification/applications/:application_id/documents/:id/download", to: "vendor_verifications#download_document"
        get "vendors/:vendor_slug/availability", to: "vendor_appointments#availability"
        get "vendors/:vendor_slug/availability/slots", to: "vendor_appointments#available_slots"
        post "vendors/:vendor_slug/appointments", to: "vendor_appointments#create"
        get "customer/saved_vendors", to: "customer_saved_vendors#index"
        post "customer/saved_vendors", to: "customer_saved_vendors#create"
        delete "customer/saved_vendors/:vendor_business_id", to: "customer_saved_vendors#destroy"
        get "customer/appointments", to: "vendor_appointments#customer_index"
        get "customer/appointments/calendar", to: "vendor_appointments#export_customer_calendar"
        post "customer/appointments/:id/cancel", to: "vendor_appointments#customer_cancel"
        post "customer/appointments/:id/reschedule", to: "vendor_appointments#customer_reschedule"
        post "customer/appointments/:id/feedback", to: "vendor_appointments#customer_feedback"
        get "vendor_businesses/:vendor_business_id/availability", to: "vendor_appointments#availability_management"
        post "vendor_businesses/:vendor_business_id/availability/rules", to: "vendor_appointments#create_rule"
        patch "vendor_businesses/:vendor_business_id/availability/rules/:id", to: "vendor_appointments#update_rule"
        delete "vendor_businesses/:vendor_business_id/availability/rules/:id", to: "vendor_appointments#destroy_rule"
        post "vendor_businesses/:vendor_business_id/availability/exceptions", to: "vendor_appointments#create_exception"
        delete "vendor_businesses/:vendor_business_id/availability/exceptions/:id", to: "vendor_appointments#destroy_exception"
        get "vendor_businesses/:vendor_business_id/appointments", to: "vendor_appointments#vendor_index"
        get "vendor_businesses/:vendor_business_id/appointments/calendar", to: "vendor_appointments#export_vendor_calendar"
        post "vendor_businesses/:vendor_business_id/appointments/:id/respond", to: "vendor_appointments#respond"
        post "vendor_businesses/:vendor_business_id/appointments/:id/cancel", to: "vendor_appointments#vendor_cancel"
        post "vendor_businesses/:vendor_business_id/appointments/:id/complete", to: "vendor_appointments#complete"
        post "vendor_businesses/:vendor_business_id/appointments/:id/feedback_response", to: "vendor_appointments#respond_to_customer_feedback"
        post "vendor_businesses/:vendor_business_id/appointments/:id/reschedule_response", to: "vendor_appointments#respond_reschedule"
        get "vendors/:vendor_slug/portfolio", to: "vendor_portfolio#index_public"
        get "vendor_businesses/:vendor_business_id/portfolio", to: "vendor_portfolio#index"
        post "vendor_businesses/:vendor_business_id/portfolio", to: "vendor_portfolio#create"
        patch "vendor_businesses/:vendor_business_id/portfolio/:id", to: "vendor_portfolio#update"
        delete "vendor_businesses/:vendor_business_id/portfolio/:id", to: "vendor_portfolio#destroy"
        post "vendors/:vendor_slug/enquiries", to: "vendor_enquiries#create"
        get "vendor_businesses/:vendor_business_id/enquiries", to: "vendor_enquiries#index"
        patch "vendor_businesses/:vendor_business_id/enquiries/:id", to: "vendor_enquiries#update"
        get "vendor_businesses/:vendor_business_id/enquiries/:vendor_enquiry_id/quotes", to: "vendor_quotes#index"
        post "vendor_businesses/:vendor_business_id/enquiries/:vendor_enquiry_id/quotes", to: "vendor_quotes#create"
        patch "vendor_businesses/:vendor_business_id/quotes/:id", to: "vendor_quotes#update"
        post "vendor_businesses/:vendor_business_id/quotes/:id/send", to: "vendor_quotes#send_quote"
        post "vendor_businesses/:vendor_business_id/quotes/:id/withdraw", to: "vendor_quotes#withdraw_quote"
        get "customer/work_orders", to: "customer_work_orders#index"
        post "customer/work_orders/:id/responses", to: "customer_work_orders#create_response"
        post "customer/work_orders/:work_order_id/review", to: "customer_vendor_reviews#create"
        get "vendor_businesses/:vendor_business_id/work_orders", to: "vendor_work_orders#index"
        patch "vendor_businesses/:vendor_business_id/work_orders/:id", to: "vendor_work_orders#update"
        post "vendor_businesses/:vendor_business_id/work_orders/:id/start", to: "vendor_work_orders#start"
        post "vendor_businesses/:vendor_business_id/work_orders/:id/complete", to: "vendor_work_orders#complete"
        post "vendor_businesses/:vendor_business_id/work_orders/:id/cancel", to: "vendor_work_orders#cancel"
        get "quotes/:id/respond", to: "vendor_quotes#show_response"
        post "quotes/:id/decision", to: "vendor_quotes#decide"
      end
      namespace :platform do
        resources :vendor_account_closure_requests, only: %i[index show] do
          member do
            post :approve
            post :reject
          end
        end
        resources :vendor_verification_applications, only: %i[index show] do
          member do
            post :approve
            post :reject
          end
        end
        get "vendor_verification_documents/:id/download", to: "vendor_verification_documents#download"
        get "vendor_businesses/:vendor_business_id/verification_history", to: "vendor_verification_applications#history"
      end

      post "email/verification/confirm", to: "email_verifications#confirm"
      post "email/verification/resend", to: "email_verifications#resend"
      delete "logout", to: "sessions#destroy"
      post "password/forgot", to: "password_resets#create"
      post "password/reset", to: "password_resets#update"
      post "subscription/linkwa_checkout", to: "linkwa_checkouts#create"
      post "webhooks/linkwa", to: "linkwa_webhooks#create"
      resources :organization_memberships, only: %i[index create update destroy]
      resource :subscription, only: :show do
        post :start_trial
        post :linkwa_verify
      end
      get "owner/dashboard", to: "owner/dashboard#show"

      get "tenant/invitations/:token", to: "tenant/invitations#show"
      post "tenant/invitations/:token/accept", to: "tenant/invitations#accept"

      get "tenant/profile", to: "tenant/profile#show"
      patch "tenant/profile", to: "tenant/profile#update"
      get "tenant/dashboard", to: "tenant/dashboard#show"
      get "tenant/leases", to: "tenant/leases#index"
      get "tenant/leases/:lease_id", to: "tenant/leases#show"
      post "tenant/leases/:lease_id/extension_requests", to: "tenant/lease_extension_requests#create"
      get "tenant/renewal_proposals", to: "tenant/renewal_proposals#index"
      post "tenant/renewal_proposals/:proposal_id/accept", to: "tenant/renewal_proposals#accept"
      post "tenant/renewal_proposals/:proposal_id/reject", to: "tenant/renewal_proposals#reject"
      get "tenant/notifications", to: "tenant/notifications#index"
      patch "tenant/notifications/:notification_id/read", to: "tenant/notifications#read"
      get "tenant/maintenance_requests", to: "tenant/maintenance_requests#index"
      post "tenant/maintenance_requests", to: "tenant/maintenance_requests#create"
      get "tenant/maintenance_requests/:maintenance_request_id", to: "tenant/maintenance_requests#show"
      get "tenant/maintenance_requests/:maintenance_request_id/documents", to: "tenant/maintenance_request_documents#index"
      post "tenant/maintenance_requests/:maintenance_request_id/documents", to: "tenant/maintenance_request_documents#create"
      get "tenant/documents/:document_id/download", to: "tenant/documents#download"
      get "tenant/properties/:property_id/photos/:photo_id/download", to: "tenant/property_photos#download"

      get "tenant_invitations", to: "tenant_invitations#index"
      post "tenant_invitations", to: "tenant_invitations#create"
      post "tenant_invitations/:id/resend", to: "tenant_invitations#resend"
      post "tenant_invitations/:id/revoke", to: "tenant_invitations#revoke"

      get "parties", to: "parties#index"
      resources :properties
      scope "properties/:property_id" do
        get  "photos",       to: "property_photos#show"
        post "photos",       to: "property_photos#create"
        get  "portfolio",    to: "portfolio#show"
        get  "buildings",    to: "buildings#index"
        get  "units",        to: "units#index"
        get  "rooms",        to: "rooms#index"
        post "buildings",    to: "buildings#create"
        post "units",        to: "units#create"
        post "rooms",        to: "rooms#create"
        patch "rooms/:room_id", to: "rooms#update"
        get  "inspections",  to: "inspections#index"
        post "inspections",  to: "inspections#create"
        get  "inspections/:inspection_id",   to: "inspection_detail#show",   as: :inspection_detail
        patch "inspections/:inspection_id",  to: "inspection_detail#update"
        get  "inspections/:inspection_id/photos", to: "inspection_photos#index",  as: :inspection_photos
        post "inspections/:inspection_id/photos", to: "inspection_photos#create"
        get  "leases", to: "leases#index"
        post "leases", to: "leases#create"
        post "leases/:lease_id/renewal_proposals", to: "lease_renewal_proposals#create"
        get "leases/:lease_id/extension_requests", to: "lease_extension_requests#index"
        post "leases/:lease_id/extension_requests/:extension_request_id/reject", to: "lease_extension_requests#reject"
        post "leases/:lease_id/extension_requests/:extension_request_id/create_proposal", to: "lease_extension_requests#create_proposal"
        get "maintenance_requests", to: "maintenance_requests#index"
        post "maintenance_requests", to: "maintenance_requests#create"
        get "maintenance_requests/:maintenance_request_id", to: "maintenance_requests#show", as: :maintenance_request
        patch "maintenance_requests/:maintenance_request_id", to: "maintenance_requests#update"
        post "maintenance_requests/:maintenance_request_id/assign", to: "maintenance_requests#assign"
        post "maintenance_requests/:maintenance_request_id/acknowledge", to: "maintenance_requests#acknowledge"
        post "maintenance_requests/:maintenance_request_id/submit_for_approval", to: "maintenance_requests#submit_for_approval"
        post "maintenance_requests/:maintenance_request_id/approve", to: "maintenance_requests#approve"
        post "maintenance_requests/:maintenance_request_id/reject", to: "maintenance_requests#reject"
        post "maintenance_requests/:maintenance_request_id/schedule", to: "maintenance_requests#schedule"
        post "maintenance_requests/:maintenance_request_id/start", to: "maintenance_requests#start"
        post "maintenance_requests/:maintenance_request_id/complete", to: "maintenance_requests#complete"
        post "maintenance_requests/:maintenance_request_id/verify", to: "maintenance_requests#verify"
        post "maintenance_requests/:maintenance_request_id/close", to: "maintenance_requests#close"
        post "maintenance_requests/:maintenance_request_id/cancel", to: "maintenance_requests#cancel"
        post "maintenance_requests/:maintenance_request_id/dispute_responsibility", to: "maintenance_requests#dispute_responsibility"
        post "maintenance_requests/:maintenance_request_id/allocations", to: "maintenance_requests#allocate_costs"
        post "maintenance_requests/:maintenance_request_id/financial_entries", to: "maintenance_requests#add_financial_entry"
        post "maintenance_requests/:maintenance_request_id/quotes", to: "maintenance_requests#create_quote"
        post "maintenance_requests/:maintenance_request_id/invoices", to: "maintenance_requests#create_invoice"
        post "maintenance_requests/:maintenance_request_id/payments", to: "maintenance_requests#create_payment"
        post "maintenance_requests/:maintenance_request_id/payments/:payment_id/mark_paid", to: "maintenance_requests#mark_payment_paid"
        get "maintenance_requests/:maintenance_request_id/documents", to: "maintenance_request_documents#index"
        post "maintenance_requests/:maintenance_request_id/documents", to: "maintenance_request_documents#create"
        get "maintenance_schedules", to: "maintenance_schedules#index"
        post "maintenance_schedules", to: "maintenance_schedules#create"
        patch "maintenance_schedules/:maintenance_schedule_id", to: "maintenance_schedules#update"
        post "maintenance_schedules/:maintenance_schedule_id/pause", to: "maintenance_schedules#pause"
        post "maintenance_schedules/:maintenance_schedule_id/resume", to: "maintenance_schedules#resume"
        post "maintenance_schedules/:maintenance_schedule_id/complete", to: "maintenance_schedules#complete"
        post "maintenance_schedules/:maintenance_schedule_id/generate", to: "maintenance_schedules#generate"
        get  "ownership",    to: "ownership#index"
        post "ownership",    to: "ownership#create"
        post "ownership/transfers", to: "ownership#transfer"
        patch "ownership/:ownership_id", to: "ownership#update"
        post "ownership/:ownership_id/close", to: "ownership#close"
        get "ownership/:ownership_id/documents", to: "ownership_documents#index"
        post "ownership/:ownership_id/documents", to: "ownership_documents#create"
        get  "assignments",  to: "assignments#index"
      end
    end
  end

  # Defines the root path route ("/")
  # root "posts#index"
end
