require "rails_helper"
require "active_record/testing/query_assertions"

RSpec.describe Attempts::Finish do
  include ActiveSupport::Testing::Assertions
  include ActiveRecord::Assertions::QueryAssertions

  subject(:result) { described_class.call(attempt: attempt, answers: answers) }

  let(:attempt) { create(:attempt) }
  let(:questions) { (1..5).map { |position| create(:question, quiz: attempt.quiz, position: position) } }
  let(:right) do
    questions.map { |question| { question_id: question.id, option_id: create(:option, :correct, question: question).id } }
  end
  let(:wrong) do
    questions.map { |question| { question_id: question.id, option_id: create(:option, question: question).id } }
  end
  let(:answers) { right }

  # Every question has both options, whichever answers an example submits.
  before { [ right, wrong ] }

  describe "scoring" do
    {
      "all correct" => [ -> { right }, 5 ],
      "all wrong" => [ -> { wrong }, 0 ],
      "3 correct and 2 wrong" => [ -> { right.first(3) + wrong.last(2) }, 3 ],
      "2 correct, 1 wrong and 2 unanswered" => [ -> { right.first(2) + [ wrong[2] ] }, 2 ],
      "no answers" => [ -> { [] }, 0 ]
    }.each do |description, (submitted, correct_count)|
      context "with #{description}" do
        let(:answers) { instance_exec(&submitted) }

        it "scores #{correct_count} of 5 and saves the submitted answers" do
          expect(result).to have_attributes(success?: true, error: nil, details: [])
          expect(attempt.reload).to have_attributes(correct_count: correct_count, total_questions: 5)
          expect(attempt.answers.map { |answer| { question_id: answer.question_id, option_id: answer.option_id } })
            .to match_array(answers)
        end
      end
    end

    it "uses the correct flags of the database, whatever the client sends" do
      claimed = wrong.map { |answer| answer.merge(correct: true, correct_count: 5) }

      described_class.call(attempt: attempt, answers: claimed)

      expect(attempt.reload.correct_count).to eq(0)
    end

    it "accepts ids sent as strings" do
      described_class.call(attempt: attempt, answers: right.map { |answer| answer.transform_values(&:to_s) })

      expect(attempt.reload.correct_count).to eq(5)
    end
  end

  it "finishes the attempt now, with the notification pending" do
    freeze_time do
      expect(result.attempt.reload).to have_attributes(finished_at: Time.current, notification_status: "pending")
    end
  end

  it "loads the options in one query" do
    assert_queries_match(/FROM "options"/, count: 1) { result }
  end

  it "keeps the stored result when the quiz gets another question later" do
    result

    expect { create(:question, quiz: attempt.quiz, position: 6) }
      .not_to change { attempt.reload.attributes.slice("correct_count", "total_questions") }
  end

  describe "invalid answers" do
    not_in_quiz = "does not belong to this quiz"
    not_in_question = "does not belong to the question"

    {
      "a question from another quiz" =>
        [ -> { [ right[0], create(:option).then { |o| { question_id: o.question_id, option_id: o.id } } ] },
          "answers[1].question_id", not_in_quiz ],
      "an unknown question" => [ -> { [ right[0].merge(question_id: 0) ] }, "answers[0].question_id", not_in_quiz ],
      "no question" => [ -> { [ right[0].except(:question_id) ] }, "answers[0].question_id", not_in_quiz ],
      "a malformed question id" =>
        [ -> { [ right[0].merge(question_id: "#{questions[0].id}abc") ] }, "answers[0].question_id", not_in_quiz ],
      "an option from another question" =>
        [ -> { [ right[0], right[1].merge(option_id: right[2][:option_id]) ] }, "answers[1].option_id", not_in_question ],
      "an unknown option" => [ -> { [ right[0].merge(option_id: 0) ] }, "answers[0].option_id", not_in_question ],
      "no option" => [ -> { [ right[0].except(:option_id) ] }, "answers[0].option_id", not_in_question ],
      "a repeated question" =>
        [ -> { [ right[0], right[1], wrong[0] ] }, "answers[2].question_id", "appears more than once" ]
    }.each do |description, (submitted, path, message)|
      context "with #{description}" do
        let(:answers) { instance_exec(&submitted) }

        it "reports #{path} and changes nothing" do
          answers

          expect { result }.not_to change { [ Answer.count, Attempt.find(attempt.id).attributes ] }
          expect(result).to have_attributes(
            success?: false, error: :validation_failed, details: [ { path: path, message: message } ]
          )
        end
      end
    end

    it "reports every problem at once" do
      submitted = [ { question_id: 0, option_id: 0 }, right[1], right[1].merge(option_id: 0) ]

      expect(described_class.call(attempt: attempt, answers: submitted).details.pluck(:path)).to eq(
        %w[answers[0].question_id answers[2].question_id answers[2].option_id]
      )
    end
  end

  describe "an attempt already finished" do
    before { described_class.call(attempt: attempt, answers: right) }

    [ [ "valid", -> { wrong } ], [ "invalid", -> { [ { question_id: 0 } ] } ] ].each do |description, submitted|
      it "refuses #{description} answers and changes nothing" do
        # Looks open in memory, as if loaded before the first submit: the service must check the database.
        stale_attempt = Attempt.find(attempt.id).tap { |record| record.finished_at = nil; record.clear_changes_information }
        second = nil

        expect { second = described_class.call(attempt: stale_attempt, answers: instance_exec(&submitted)) }
          .not_to change { [ Attempt.find(attempt.id).attributes, Answer.order(:id).map(&:attributes) ] }
        expect(second).to have_attributes(success?: false, error: :already_finished, details: [])
      end
    end
  end

  it "saves nothing when finishing the attempt fails" do
    allow(attempt).to receive(:update!).and_raise(ActiveRecord::StatementInvalid)

    expect { expect { result }.to raise_error(ActiveRecord::StatementInvalid) }.not_to change(Answer, :count)
    expect(Attempt.find(attempt.id)).to have_attributes(finished_at: nil, correct_count: nil, notification_status: nil)
  end
end
