class ApplicationJob < ActiveJob::Base
  # Jobs share the primary database with the application. Enqueue only after
  # the surrounding transaction commits so workers never observe uncommitted data.
  self.enqueue_after_transaction_commit = true

  retry_on ActiveRecord::Deadlocked, wait: 5.seconds, attempts: 3
  discard_on ActiveJob::DeserializationError
end
