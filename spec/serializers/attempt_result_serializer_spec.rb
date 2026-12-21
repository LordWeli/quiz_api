require "rails_helper"

RSpec.describe AttemptResultSerializer do
  let(:right) { build_stubbed(:option, :correct) }
  let(:wrong) { build_stubbed(:option) }
  let(:question) { build_stubbed(:question, body: "Created?", explanation: "201.", position: 1, options: [ wrong, right ]) }
  let(:quiz) { build_stubbed(:quiz, title: "HTTP", questions: [ question ]) }
  let(:answers) { [] }
  let(:attempt) do
    build_stubbed(
      :attempt, quiz: quiz, answers: answers, correct_count: 0, total_questions: 1, notification_status: "pending",
      started_at: Time.utc(2026, 12, 21, 19, 50), finished_at: Time.utc(2026, 12, 21, 19, 58)
    )
  end

  it "returns only the allowed fields, with null for an unanswered question" do
    expect(described_class.new(attempt).to_h).to eq(
      "id" => attempt.id,
      "status" => "finished",
      "quiz" => { id: quiz.id, title: "HTTP" },
      "user_id" => attempt.user_id,
      "started_at" => "2026-12-21T19:50:00Z",
      "finished_at" => "2026-12-21T19:58:00Z",
      "score" => { correct: 0, total: 1, percentage: 0.0 },
      "performance_message" => "Keep studying. Review the explanations and try again.",
      "notification_status" => "pending",
      "results" => [
        {
          "question_id" => question.id,
          "position" => 1,
          "body" => "Created?",
          "selected_option_id" => nil,
          "correct_option_id" => right.id,
          "correct" => false,
          "explanation" => "201."
        }
      ]
    )
  end

  { "right" => true, "wrong" => false }.each do |choice, correct|
    context "with the #{choice} option selected" do
      let(:selected) { public_send(choice) }
      let(:answers) { [ build_stubbed(:answer, question: question, option: selected) ] }

      it "marks the question as #{correct ? 'correct' : 'incorrect'}" do
        expect(described_class.new(attempt).to_h["results"].first).to include(
          "selected_option_id" => selected.id, "correct_option_id" => right.id, "correct" => correct
        )
      end
    end
  end

  it "refuses an open attempt, which must not show the answer key" do
    expect { described_class.new(build_stubbed(:attempt)) }.to raise_error(ArgumentError)
  end
end
