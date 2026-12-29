
module VendorWorkspaceAuthorization
  extend ActiveSupport::Concern

  private

  def require_vendor_workspace!
    membership = Current.membership

    unless Current.workspace == "vendor" &&
           membership.is_a?(VendorMembership) &&
           membership.user_id == current_user&.id &&
           membership.active?
      return render json: { error: "Not authorized" }, status: :forbidden
    end
  end

  def set_current_vendor_membership
    membership = Current.membership

    unless Current.workspace == "vendor" &&
           membership.is_a?(VendorMembership) &&
           membership.user_id == current_user&.id &&
           membership.active?
      return render json: { error: "Not authorized" }, status: :forbidden
    end

    if params[:vendor_business_id].present? &&
       params[:vendor_business_id].to_s != membership.vendor_business_id.to_s
      return render json: { error: "Not authorized" }, status: :forbidden
    end

    @vendor_membership = membership
    @actor_membership = membership
    @vendor_business = membership.vendor_business
  end
end
