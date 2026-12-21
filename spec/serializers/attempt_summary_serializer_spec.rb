require "rails_helper"

RSpec.describe AttemptSummarySerializer do
  let(:attempt) do
    build_stubbed(
      :attempt, quiz: build_stubbed(:quiz, title: "HTTP"), correct_count: 4, total_questions: 5,
      notification_status: "sent", started_at: Time.utc(2026, 12, 21, 19, 50), finished_at: Time.utc(2026, 12, 21, 19, 58)
    )
  end

  it "returns only the allowed fields" do
    expect(described_class.new(attempt).to_h).to eq(
      "id" => attempt.id,
      "quiz" => { id: attempt.quiz.id, title: "HTTP" },
      "started_at" => "2026-12-21T19:50:00Z",
      "finished_at" => "2026-12-21T19:58:00Z",
      "score" => { correct: 4, total: 5, percentage: 80.0 },
      "performance_message" => "Excellent! You know this topic well.",
      "notification_status" => "sent"
    )
  end

  it "refuses a list with an open attempt" do
    expect { described_class.new([ attempt, build_stubbed(:attempt) ]) }.to raise_error(ArgumentError)
  end
end
