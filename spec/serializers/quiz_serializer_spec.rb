require "rails_helper"

RSpec.describe QuizSerializer do
  let(:question) { build_stubbed(:question, body: "Created?", position: 1, options: []) }
  let(:quiz) { build_stubbed(:quiz, title: "HTTP", description: "Codes", questions: [ question ]) }

  it "returns only the allowed fields" do
    expect(described_class.new(quiz).to_h).to eq(
      "id" => quiz.id,
      "title" => "HTTP",
      "description" => "Codes",
      "questions" => [ { "id" => question.id, "body" => "Created?", "position" => 1, "options" => [] } ]
    )
  end
end
