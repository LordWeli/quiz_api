require "rails_helper"

RSpec.describe OptionSerializer do
  let(:option) { build_stubbed(:option, :correct, body: "201") }

  it "returns only the allowed fields" do
    expect(described_class.new(option).to_h).to eq("id" => option.id, "body" => "201")
  end
end
