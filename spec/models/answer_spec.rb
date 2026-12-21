require "rails_helper"

RSpec.describe Answer do
  include_examples "a required association", :attempt
  include_examples "a required association", :question
  include_examples "a required association", :option

  it "accepts an option of the question and a question of the attempt's quiz" do
    expect(build_stubbed(:answer)).to be_valid
  end

  it "rejects an option from another question" do
    answer = build_stubbed(:answer, option: build_stubbed(:option))

    expect(answer).not_to be_valid
    expect(answer.errors[:option]).to eq([ "must belong to the question" ])
  end

  it "rejects a question from another quiz" do
    answer = build_stubbed(:answer, question: build_stubbed(:question))

    expect(answer).not_to be_valid
    expect(answer.errors[:question]).to eq([ "must belong to the attempt's quiz" ])
  end

  it "refuses a second answer for the same attempt and question in the database" do
    answer = create(:answer)
    other_option = create(:option, question: answer.question)

    expect { create(:answer, attempt: answer.attempt, question: answer.question, option: other_option) }
      .to raise_error(ActiveRecord::RecordNotUnique)
  end
end
