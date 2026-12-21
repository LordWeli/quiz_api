require "rails_helper"

RSpec.describe AttemptMailer do
  describe "#result_summary" do
    let(:user) { build_stubbed(:user, name: "Ana O'Neil", email: "ana@example.com") }
    let(:attempt) do
      build_stubbed(:attempt, user: user, quiz: build_stubbed(:quiz, title: "Tokens & prompts"),
        correct_count: 4, total_questions: 5, finished_at: Time.utc(2026, 12, 21, 19, 58))
    end
    let(:mail) { described_class.result_summary(attempt) }

    it "is addressed to the user, with the quiz in the subject" do
      expect(mail).to have_attributes(to: [ "ana@example.com" ], subject: "Your result: Tokens & prompts")
    end

    it "is a plain text message with the result" do
      expect(mail.mime_type).to eq("text/plain")
      expect(mail.body.decoded).to include(
        "Ana O'Neil", "ana@example.com", "Tokens & prompts", "4/5", "80.0%",
        "Excellent! You know this topic well.", "2026-12-21 19:58:00 UTC"
      )
    end
  end
end
