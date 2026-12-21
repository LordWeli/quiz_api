# In to_prepare because MockEmailDelivery is reloaded in development.
Rails.application.config.to_prepare do
  ActionMailer::Base.add_delivery_method :mock, MockEmailDelivery
end
