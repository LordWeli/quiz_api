require "rails_helper"

RSpec.describe FactoryBot do
  described_class.factories.map(&:name).each do |factory_name|
    it "saves a valid #{factory_name}" do
      expect(create(factory_name)).to be_persisted.and be_valid
    end
  end
end
