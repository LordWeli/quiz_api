class SendAttemptResultEmailJob < ApplicationJob
  MAX_ATTEMPTS = 5
  # Seconds between attempts, for example 2. By default each wait is longer than the last: about 3 s, 18 s, 83 s, 258 s.
  RETRY_WAIT = ENV["EMAIL_RETRY_WAIT"].present? ? Integer(ENV["EMAIL_RETRY_WAIT"]) : :polynomially_longer

  # Handlers declared later are checked first, so this one only gets the errors that no other handles.
  rescue_from(StandardError) { |error| give_up(error) }

  retry_on MockEmailDelivery::DeliveryError, wait: RETRY_WAIT, attempts: MAX_ATTEMPTS do |job, error|
    job.give_up(error)
  end

  # The job receives an id, so a missing record raises RecordNotFound.
  discard_on ActiveJob::DeserializationError, ActiveRecord::RecordNotFound

  def perform(attempt_id)
    attempt = Attempt.find(attempt_id)

    # A duplicate job waits for the lock, and then finds the e-mail already sent.
    attempt.with_lock do
      next if !attempt.finished? || attempt.notification_sent?

      AttemptMailer.result_summary(attempt).deliver_now
      attempt.notification_sent!
    end
  end

  # Raises the error again, so that the queue keeps the job in its failed executions.
  def give_up(error)
    attempt_id = arguments.first
    logger.error("Result e-mail of attempt #{attempt_id} failed: #{error.class}: #{error.message}")

    attempt = Attempt.find_by(id: attempt_id)
    attempt&.with_lock { attempt.notification_failed! if attempt.notification_pending? }

    raise error
  end
end
