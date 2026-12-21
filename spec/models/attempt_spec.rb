require "rails_helper"

RSpec.describe Attempt do
  include_examples "a required field", :attempt, :started_at
  include_examples "a required association", :user
  include_examples "a required association", :quiz

  it "has many answers" do
    answer = create(:answer)
    attempt = answer.attempt

    expect(attempt.reload.answers).to eq([ answer ])
    expect(answer.reload.attempt).to eq(attempt)
  end

  it "leaves the result empty while in progress" do
    expect(create(:attempt).reload).to have_attributes(
      finished_at: nil, correct_count: nil, total_questions: nil, notification_status: nil
    )
  end

  it "stores a retake as a new row" do
    attempt = create(:attempt)
    retake = create(:attempt, user: attempt.user, quiz: attempt.quiz)

    expect(attempt.user.attempts).to contain_exactly(attempt, retake)
  end

  it "is in progress until it has a finish time" do
    expect(build_stubbed(:attempt, finished_at: nil)).to have_attributes(status: "in_progress", finished?: false)
    expect(build_stubbed(:attempt, finished_at: Time.current)).to have_attributes(status: "finished", finished?: true)
  end

  describe "notification_status" do
    %w[pending sent failed].each do |status|
      it "stores #{status} as a string" do
        attempt = create(:attempt, notification_status: status)

        expect(attempt.reload.notification_status_before_type_cast).to eq(status)
      end
    end

    it "rejects an unknown value" do
      expect { build_stubbed(:attempt, notification_status: "lost") }.to raise_error(ArgumentError)
    end
  end
end
