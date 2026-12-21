require "rails_helper"

RSpec.describe User do
  include_examples "a required field", :user, :name
  include_examples "a required field", :user, :email

  it "has many attempts" do
    user = create(:user)
    attempt = create(:attempt, user: user)

    expect(user.reload.attempts).to eq([ attempt ])
    expect(attempt.reload.user).to eq(user)
  end

  describe "email" do
    it "is normalized to lowercase without surrounding spaces" do
      expect(create(:user, email: " Ada@Example.COM ").reload.email).to eq("ada@example.com")
    end

    [ "ada@example.com", "ADA@EXAMPLE.COM" ].each do |duplicate|
      it "rejects #{duplicate} when ada@example.com is taken" do
        create(:user, email: "ada@example.com")
        user = build(:user, email: duplicate)

        expect(user).not_to be_valid
        expect(user.errors).to be_of_kind(:email, :taken)
      end
    end

    [ "ada", "ada@", "@example.com", "ada lovelace@example.com" ].each do |malformed|
      it "rejects the format of #{malformed.inspect}" do
        user = build(:user, email: malformed)

        expect(user).not_to be_valid
        expect(user.errors).to be_of_kind(:email, :invalid)
      end
    end

    it "is unique in the database" do
      create(:user, email: "ada@example.com")

      expect { build(:user, email: "ada@example.com").save!(validate: false) }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end
  end
end
