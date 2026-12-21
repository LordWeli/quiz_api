require "rails_helper"

RSpec.describe UserSerializer do
  let(:user) { build_stubbed(:user, name: "Ana Souza", email: "ana@example.com") }

  it "returns only the allowed fields" do
    expect(described_class.new(user).to_h).to eq(
      "id" => user.id, "name" => "Ana Souza", "email" => "ana@example.com"
    )
  end
end
