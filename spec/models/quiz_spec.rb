require "rails_helper"

RSpec.describe Quiz do
  include_examples "a required field", :quiz, :title

  it "accepts a missing description" do
    expect(build_stubbed(:quiz, description: nil)).to be_valid
  end

  it "has many questions" do
    quiz = create(:quiz)
    question = create(:question, quiz: quiz)

    expect(quiz.reload.questions).to eq([ question ])
    expect(question.reload.quiz).to eq(quiz)
  end

  it "has many attempts" do
    quiz = create(:quiz)
    attempt = create(:attempt, quiz: quiz)

    expect(quiz.reload.attempts).to eq([ attempt ])
    expect(attempt.reload.quiz).to eq(quiz)
  end

  describe "#destroy" do
    let(:quiz) { create(:quiz) }
    let!(:option) { create(:option, question: create(:question, quiz: quiz)) }

    it "destroys its questions and their options" do
      expect(quiz.reload.destroy).to be_truthy
      expect(Question.count).to eq(0)
      expect(Option.count).to eq(0)
    end

    it "is refused when there are attempts, keeping the questions" do
      create(:attempt, quiz: quiz)

      expect(quiz.reload.destroy).to be(false)
      expect(quiz.errors[:base]).to be_present
      expect(described_class.exists?(quiz.id)).to be(true)
      expect(Option.exists?(option.id)).to be(true)
    end
  end
end
