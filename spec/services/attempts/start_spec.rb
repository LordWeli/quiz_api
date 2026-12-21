require "rails_helper"

RSpec.describe Attempts::Start do
  subject(:attempt) { described_class.call(user: user, quiz: quiz) }

  let(:user) { create(:user) }
  let(:quiz) { create(:quiz) }

  it "creates an open attempt that starts now, without a result" do
    freeze_time do
      expect(attempt.reload).to have_attributes(
        user: user, quiz: quiz, started_at: Time.current,
        finished_at: nil, correct_count: nil, total_questions: nil, notification_status: nil
      )
    end
  end

  it "creates a new attempt and leaves the earlier ones unchanged" do
    open_attempt = create(:attempt, user: user, quiz: quiz, started_at: 2.days.ago)
    finished_attempt = create(:attempt, user: user, quiz: quiz, started_at: 3.days.ago, finished_at: 1.day.ago,
      correct_count: 1, total_questions: 2, notification_status: "sent")

    expect { attempt }.not_to change { [ open_attempt, finished_attempt ].map { |record| record.reload.attributes } }
    expect(user.attempts).to contain_exactly(open_attempt, finished_attempt, attempt)
  end
end
