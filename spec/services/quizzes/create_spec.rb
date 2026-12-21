require "rails_helper"

RSpec.describe Quizzes::Create do
  subject(:result) { described_class.call(input) }

  let(:input) { { title: "HTTP", description: "Codes", questions: questions } }
  let(:questions) { [ question, { body: "Second", explanation: "Because 2", options: options } ] }
  let(:question) { { body: "First", explanation: "Because 1", options: options } }
  let(:options) { [ { body: "A" }, { body: "B", correct: true }, { body: "C", correct: false } ] }
  let(:record_counts) { -> { [ Quiz, Question, Option ].map(&:count) } }

  describe "with valid input" do
    it "succeeds without errors" do
      expect(result).to have_attributes(success?: true, quiz: be_persisted, errors: [])
    end

    it "saves the quiz, with positions in the order of the array" do
      quiz = Quiz.find(result.quiz.id)

      expect(quiz).to have_attributes(title: "HTTP", description: "Codes")
      expect(quiz.questions.pluck(:position, :body, :explanation)).to eq(
        [ [ 1, "First", "Because 1" ], [ 2, "Second", "Because 2" ] ]
      )
    end

    it "saves the options of every question, not correct by default" do
      saved = Quiz.find(result.quiz.id).questions.map { |record| record.options.pluck(:body, :correct) }

      expect(saved).to eq([ [ [ "A", false ], [ "B", true ], [ "C", false ] ] ] * 2)
    end

    it "treats a null correct as false" do
      options.first[:correct] = nil

      expect(result).to be_success
      expect(Option.where(body: "A").pluck(:correct)).to all(be(false))
    end

    it "accepts a missing description" do
      input.delete(:description)

      expect(result).to be_success
    end

    it "accepts 50 questions" do
      input[:questions] = [ question ] * 50

      expect(result).to be_success
    end

    [ 2, 6 ].each do |size|
      it "accepts #{size} options" do
        question[:options] = [ { body: "Yes", correct: true } ] + [ { body: "No" } ] * (size - 1)

        expect(result).to be_success
      end
    end
  end

  describe "with invalid input" do
    blank = "can't be blank"
    one_correct = "must have exactly one correct option"
    options_size = "must have between 2 and 6 items"
    questions_size = "must have between 1 and 50 items"
    right = { body: "Yes", correct: true }
    wrong = { body: "No", correct: false }

    {
      "no title" => [ { title: nil }, "title", blank ],
      "a title with only spaces" => [ { title: "  " }, "title", blank ],
      "missing questions" => [ { questions: nil }, "questions", questions_size ],
      "no questions" => [ { questions: [] }, "questions", questions_size ],
      "questions that are not a list" => [ { questions: { body: "First" } }, "questions", questions_size ]
    }.each do |description, (changes, path, message)|
      it "rejects #{description}" do
        input.merge!(changes)

        expect { result }.not_to change { record_counts.call }
        expect(result).to have_attributes(success?: false, quiz: nil, errors: [ { path: path, message: message } ])
      end
    end

    it "rejects more than 50 questions" do
      input[:questions] = [ question ] * 51

      expect { result }.not_to change { record_counts.call }
      expect(result).to have_attributes(
        success?: false, quiz: nil, errors: [ { path: "questions", message: questions_size } ]
      )
    end

    {
      "no body" => [ { body: "" }, "questions[1].body", blank ],
      "no explanation" => [ { explanation: nil }, "questions[1].explanation", blank ],
      "fewer than 2 options" => [ { options: [ right ] }, "questions[1].options", options_size ],
      "more than 6 options" => [ { options: [ right ] + [ wrong ] * 6 }, "questions[1].options", options_size ],
      "zero correct options" => [ { options: [ wrong, wrong ] }, "questions[1].options", one_correct ],
      "two correct options" => [ { options: [ right, right ] }, "questions[1].options", one_correct ],
      "an option without body" => [ { options: [ right, { body: " " } ] }, "questions[1].options[1].body", blank ]
    }.each do |description, (changes, path, message)|
      it "rejects a question with #{description}" do
        questions.last.merge!(changes)

        expect { result }.not_to change { record_counts.call }
        expect(result).to have_attributes(success?: false, quiz: nil, errors: [ { path: path, message: message } ])
      end
    end

    it "reports every problem at once" do
      input[:title] = ""
      questions.first[:explanation] = ""
      questions.last[:options] = []

      expect(result.errors).to eq(
        [
          { path: "title", message: blank },
          { path: "questions[0].explanation", message: blank },
          { path: "questions[1].options", message: options_size },
          { path: "questions[1].options", message: one_correct }
        ]
      )
    end
  end

  it "saves nothing when the database refuses the last question" do
    questions.last[:options] = [ { body: "A", correct: true }, { body: "B", correct: true } ]
    service = described_class.new(input)
    allow(service).to receive(:validation_errors).and_return([])

    expect { expect { service.call }.to raise_error(ActiveRecord::RecordNotUnique) }
      .not_to change { record_counts.call }
  end
end
