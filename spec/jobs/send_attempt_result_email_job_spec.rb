require "rails_helper"

RSpec.describe SendAttemptResultEmailJob, type: :job do
  include ActiveJob::TestHelper

  let(:attempt) { create(:attempt, :finished) }
  let(:deliveries) { ActionMailer::Base.deliveries }
  let(:delivery_error) { MockEmailDelivery::DeliveryError }

  before { deliveries.clear }

  it "sends the result to the user and sets sent" do
    described_class.perform_now(attempt.id)

    expect(deliveries.map(&:to)).to eq([ [ attempt.user.email ] ])
    expect(attempt.reload.notification_status).to eq("sent")
  end

  it "sends only once when the job is duplicated" do
    2.times { described_class.perform_now(attempt.id) }

    expect(deliveries.size).to eq(1)
  end

  it "does nothing when the e-mail was already sent" do
    attempt.notification_sent!

    expect { described_class.perform_now(attempt.id) }.not_to change { attempt.reload.attributes }
    expect(deliveries).to be_empty
  end

  it "does nothing when the attempt is not finished" do
    open_attempt = create(:attempt, :in_progress)

    expect { described_class.perform_now(open_attempt.id) }.not_to change { open_attempt.reload.attributes }
    expect(deliveries).to be_empty
  end

  it "is discarded when the attempt does not exist" do
    expect { described_class.perform_now(0) }.not_to have_enqueued_job
    expect(deliveries).to be_empty
  end

  it "tries 5 times, waiting longer each time" do
    expect(described_class::MAX_ATTEMPTS).to eq(5)
    expect(described_class::RETRY_WAIT).to eq(:polynomially_longer)
  end

  describe "when delivery fails" do
    before { allow_any_instance_of(Mail::TestMailer).to receive(:deliver!).and_raise(delivery_error, "mailbox down") }

    it "schedules a retry with a wait and stays pending" do
      freeze_time do
        expect { described_class.perform_now(attempt.id) }
          .to have_enqueued_job(described_class).with(attempt.id).once.at(a_value > 2.seconds.from_now)
      end
      expect(attempt.reload.notification_status).to eq("pending")
    end

    it "sets failed, logs and raises the error after the last attempt" do
      allow(ActiveJob::Base.logger).to receive(:error)

      described_class.perform_later(attempt.id)
      # Each round runs the retry scheduled by the one before.
      4.times { perform_enqueued_jobs }
      expect(attempt.reload.notification_status).to eq("pending")
      expect { perform_enqueued_jobs }.to raise_error(delivery_error, "mailbox down")

      expect(performed_jobs.size).to eq(5)
      expect(attempt.reload.notification_status).to eq("failed")
      expect(ActiveJob::Base.logger).to have_received(:error).with(/attempt #{attempt.id} failed: .*mailbox down/)
    end
  end

  it "sends when a later attempt works" do
    calls = 0
    allow_any_instance_of(Mail::TestMailer).to receive(:deliver!) { (calls += 1) < 3 ? raise(delivery_error) : nil }

    perform_enqueued_jobs { described_class.perform_later(attempt.id) }

    expect(calls).to eq(3)
    expect(attempt.reload.notification_status).to eq("sent")
  end

  it "sets failed without retrying on an unexpected error" do
    allow(AttemptMailer).to receive(:result_summary).and_raise(KeyError)

    expect { expect { described_class.perform_now(attempt.id) }.to raise_error(KeyError) }.not_to have_enqueued_job
    expect(attempt.reload.notification_status).to eq("failed")
  end

  it "never changes a sent attempt to failed" do
    attempt.notification_sent!

    expect { described_class.new(attempt.id).give_up(delivery_error.new) }.to raise_error(delivery_error)
    expect(attempt.reload.notification_status).to eq("sent")
  end
end
