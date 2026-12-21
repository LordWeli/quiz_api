require "rails_helper"

RSpec.describe Option do
  include_examples "a required field", :option, :body
  include_examples "a required association", :question

  it "is not correct by default" do
    expect(described_class.new.correct).to be(false)
  end

  it "has many answers" do
    answer = create(:answer)
    option = answer.option

    expect(option.reload.answers).to eq([ answer ])
    expect(answer.reload.option).to eq(option)
  end

  describe "correct options in the same question" do
    let(:question) { create(:question) }

    before { create(:option, :correct, question: question) }

    it "refuses a second one in the database" do
      expect { create(:option, :correct, question: question) }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "allows several incorrect ones" do
      create_list(:option, 2, question: question)

      expect(question.options.where(correct: false).count).to eq(2)
    end
  end
end
