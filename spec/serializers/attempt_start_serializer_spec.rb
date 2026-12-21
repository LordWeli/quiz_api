require "rails_helper"

RSpec.describe AttemptStartSerializer do
  let(:option) { build_stubbed(:option, :correct, body: "201") }
  let(:question) { build_stubbed(:question, body: "Created?", position: 1, options: [ option ]) }
  let(:quiz) { build_stubbed(:quiz, questions: [ question ]) }
  let(:attempt) { build_stubbed(:attempt, quiz: quiz, started_at: Time.utc(2026, 12, 21, 19, 50)) }

  it "returns only the allowed fields" do
    expect(described_class.new(attempt).to_h).to eq(
      "id" => attempt.id,
      "status" => "in_progress",
      "quiz_id" => quiz.id,
      "user_id" => attempt.user_id,
      "started_at" => "2026-12-21T19:50:00Z",
      "questions" => [
        {
          "id" => question.id,
          "body" => "Created?",
          "position" => 1,
          "options" => [ { "id" => option.id, "body" => "201" } ]
        }
      ]
    )
  end
end
