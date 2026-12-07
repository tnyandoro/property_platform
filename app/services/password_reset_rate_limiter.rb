class PasswordResetRateLimiter
  RETENTION_PERIOD = 24.hours

  def self.allowed?(scope:, value:, limit:, period:)
    connection = ActiveRecord::Base.connection
    now = Time.current
    digest = OpenSSL::HMAC.hexdigest(
      "SHA256",
      Rails.application.secret_key_base,
      "#{scope}:#{value}"
    )

    quoted_digest = connection.quote(digest)
    quoted_now = connection.quote(now)
    window_seconds = period.to_i

    reset_window = <<~SQL.squish
      password_reset_rate_limits.window_started_at
      <= #{quoted_now}::timestamp - INTERVAL '#{window_seconds} seconds'
    SQL

    result = connection.exec_query(<<~SQL)
      INSERT INTO password_reset_rate_limits
        (key_digest, window_started_at, request_count, created_at, updated_at)
      VALUES
        (#{quoted_digest}, #{quoted_now}, 1, #{quoted_now}, #{quoted_now})
      ON CONFLICT (key_digest) DO UPDATE SET
        window_started_at = CASE
          WHEN #{reset_window} THEN #{quoted_now}
          ELSE password_reset_rate_limits.window_started_at
        END,
        request_count = CASE
          WHEN #{reset_window} THEN 1
          ELSE password_reset_rate_limits.request_count + 1
        END,
        updated_at = #{quoted_now}
      RETURNING request_count
    SQL

    connection.execute(<<~SQL)
      DELETE FROM password_reset_rate_limits
      WHERE window_started_at < #{connection.quote(RETENTION_PERIOD.ago)}
    SQL

    result.first.fetch("request_count").to_i <= limit
  end
end
