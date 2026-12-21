require "rails_helper"

RSpec.describe Question do
  include_examples "a required field", :question, :body
  include_examples "a required field", :question, :explanation
  include_examples "a required field", :question, :position
  include_examples "a required association", :quiz

  it "has many options" do
    question = create(:question)
    option = create(:option, question: question)

    expect(question.reload.options).to eq([ option ])
    expect(option.reload.question).to eq(question)
  end

  it "has many answers" do
    answer = create(:answer)
    question = answer.question

    expect(question.reload.answers).to eq([ answer ])
    expect(answer.reload.question).to eq(question)
  end

  it "has a unique position per quiz in the database" do
    question = create(:question, position: 1)

    expect { create(:question, quiz: question.quiz, position: 1) }
      .to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "can repeat a position in another quiz" do
    create(:question, position: 1)

    expect(create(:question, position: 1)).to be_persisted
  end
end
