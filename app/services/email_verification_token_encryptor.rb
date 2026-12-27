class EmailVerificationTokenEncryptor
  PURPOSE = "email_verification"
  SALT = "email-verification-email-token"

  def self.encrypt(token)
    encryptor.encrypt_and_sign(token, purpose: PURPOSE)
  end

  def self.decrypt(encrypted_token)
    encryptor.decrypt_and_verify(encrypted_token, purpose: PURPOSE)
  end

  def self.encryptor
    key = Rails.application.key_generator.generate_key(
      SALT,
      ActiveSupport::MessageEncryptor.key_len
    )

    ActiveSupport::MessageEncryptor.new(key)
  end

  private_class_method :encryptor
end
