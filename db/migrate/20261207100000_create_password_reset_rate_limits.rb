class CreatePasswordResetRateLimits < ActiveRecord::Migration[8.1]
  def change
    create_table :password_reset_rate_limits, id: :uuid do |t|
      t.string :key_digest, null: false
      t.datetime :window_started_at, null: false
      t.integer :request_count, null: false, default: 0

      t.timestamps
    end

    add_index :password_reset_rate_limits, :key_digest, unique: true
    add_index :password_reset_rate_limits, :window_started_at
  end
end
