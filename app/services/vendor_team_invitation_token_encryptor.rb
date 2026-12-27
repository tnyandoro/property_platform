class VendorTeamInvitationTokenEncryptor
  PURPOSE = "vendor_team_invitation_email"

  def self.encrypt(token)
    encryptor.encrypt_and_sign(token, purpose: PURPOSE)
  end

  def self.decrypt(token)
    encryptor.decrypt_and_verify(token, purpose: PURPOSE)
  end

  def self.encryptor
    key = Rails.application.key_generator.generate_key("vendor-team-invitation-email-token", ActiveSupport::MessageEncryptor.key_len)
    ActiveSupport::MessageEncryptor.new(key)
  end

  private_class_method :encryptor
end
