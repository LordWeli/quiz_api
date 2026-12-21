# Action Mailer delivery method that sends nothing: it only writes the message to the log.
# Set MOCK_EMAIL_FAIL=true in the worker's environment to make every delivery fail.
class MockEmailDelivery
  class DeliveryError < StandardError; end

  # Required by Action Mailer.
  attr_reader :settings

  def initialize(settings)
    @settings = settings
  end

  def deliver!(mail)
    if ActiveModel::Type::Boolean.new.cast(ENV["MOCK_EMAIL_FAIL"])
      raise DeliveryError, "Mock e-mail delivery failed (MOCK_EMAIL_FAIL is set)"
    end

    Rails.logger.info("[MockEmailDelivery] To: #{mail.to.join(', ')} | Subject: #{mail.subject}\n#{mail.body.decoded}")
  end
end
