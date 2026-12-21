require "rails_helper"

RSpec.describe QuestionSerializer do
  let(:option) { build_stubbed(:option, :correct, body: "201") }
  let(:question) { build_stubbed(:question, body: "Created?", position: 3, options: [ option ]) }

  it "returns only the allowed fields" do
    expect(described_class.new(question).to_h).to eq(
      "id" => question.id,
      "body" => "Created?",
      "position" => 3,
      "options" => [ { "id" => option.id, "body" => "201" } ]
    )
  end
end
