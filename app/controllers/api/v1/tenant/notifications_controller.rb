module Api
  module V1
    module Tenant
      class NotificationsController < BaseController
        def index
          render json: tenant_notifications.map { |notification| notification_payload(notification) }
        end

        def read
          notification = tenant_notifications.unread.find(params[:notification_id])
          notification.update!(read_at: Time.current)
          render json: notification_payload(notification)
        end

        private

        def tenant_notifications
          @tenant_profile.tenant_notifications
            .where(organization_id: current_organization.id)
            .order(created_at: :desc)
            .limit(50)
        end

        def notification_payload(notification)
          {
            id: notification.id,
            notification_type: notification.notification_type,
            title: notification.title,
            body: notification.body,
            created_at: notification.created_at,
            read_at: notification.read_at
          }
        end
      end
    end
  end
end
