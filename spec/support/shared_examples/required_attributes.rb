RSpec.shared_examples "a required field" do |factory_name, field|
  it "requires #{field}" do
    record = build_stubbed(factory_name, field => nil)

    expect(record).not_to be_valid
    expect(record.errors).to be_of_kind(field, :blank)
  end
end

RSpec.shared_examples "a required association" do |association|
  it "requires #{association}" do
    record = described_class.new

    expect(record).not_to be_valid
    expect(record.errors).to be_of_kind(association, :blank)
  end
end
