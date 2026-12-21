require "rails_helper"

RSpec.describe QuizSummarySerializer do
  let(:quiz) { build_stubbed(:quiz, title: "HTTP", description: "Codes") }

  it "returns only the allowed fields" do
    summary = described_class.new(quiz, params: { questions_counts: { quiz.id => 5 } }).to_h

    expect(summary).to eq("id" => quiz.id, "title" => "HTTP", "description" => "Codes", "questions_count" => 5)
  end

  it "counts 0 for a quiz without questions" do
    summary = described_class.new(quiz, params: { questions_counts: {} }).to_h

    expect(summary["questions_count"]).to eq(0)
  end
end
