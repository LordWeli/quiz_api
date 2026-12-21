require "rails_helper"

RSpec.describe MockEmailDelivery do
  subject(:deliver) { described_class.new({}).deliver!(mail) }

  let(:mail) { Mail.new(to: "ana@example.com", subject: "Your result", body: "Score: 4/5") }

  before do
    allow(Rails.logger).to receive(:info)
    allow(ENV).to receive(:[]).and_call_original
  end

  it "is available to Action Mailer as :mock" do
    expect(ActionMailer::Base.delivery_methods[:mock]).to eq(described_class)
  end

  [ nil, "", "false" ].each do |value|
    it "writes the message to the log when MOCK_EMAIL_FAIL is #{value.inspect}" do
      allow(ENV).to receive(:[]).with("MOCK_EMAIL_FAIL").and_return(value)

      deliver

      expect(Rails.logger).to have_received(:info).with(/ana@example\.com.*Your result.*Score: 4\/5/m)
    end
  end

  it "fails without logging the message when MOCK_EMAIL_FAIL is true" do
    allow(ENV).to receive(:[]).with("MOCK_EMAIL_FAIL").and_return("true")

    expect { deliver }.to raise_error(described_class::DeliveryError)
    expect(Rails.logger).not_to have_received(:info)
  end
end
