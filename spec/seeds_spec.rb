require "rails_helper"

RSpec.describe "db/seeds.rb" do
  let(:seeds_path) { Rails.root.join("db/seeds.rb") }
  let(:record_counts) { -> { [ Quiz, Question, Option ].map(&:count) } }

  before { load seeds_path }

  it "creates at least 2 quizzes" do
    expect(Quiz.count).to be >= 2
  end

  it "gives each quiz 5 or more questions, with positions from 1 to N" do
    positions = Quiz.all.map { |quiz| quiz.questions.order(:position).pluck(:position) }

    expect(positions).to all(satisfy { |list| list.size >= 5 && list == (1..list.size).to_a })
  end

  it "gives every question an explanation" do
    expect(Question.pluck(:explanation)).to all(be_present)
  end

  it "gives every question 4 options" do
    expect(Question.all.map { |question| question.options.count }).to all(eq(4))
  end

  it "gives every question exactly one correct option" do
    expect(Question.all.map { |question| question.options.where(correct: true).count }).to all(eq(1))
  end

  it "varies the place of the correct option within each quiz" do
    places = Quiz.all.map do |quiz|
      quiz.questions.map { |question| question.options.order(:id).pluck(:correct).index(true) }.uniq
    end

    expect(places).to all(have_attributes(size: be > 1))
  end

  it "does not create users, attempts or answers" do
    expect([ User, Attempt, Answer ].map(&:count)).to all(eq(0))
  end

  it "creates no duplicates when loaded twice" do
    expect { load seeds_path }.not_to change { record_counts.call }
  end

  it "leaves nothing half created when a record fails" do
    # The last question already has another correct option, so the seeds fail at the end.
    Quiz.order(:id).first.destroy!
    Question.order(:id).last.options.find_by!(correct: true).update!(body: "Another correct option")

    counts = record_counts.call

    expect { load seeds_path }.to raise_error(ActiveRecord::ActiveRecordError)
    expect(record_counts.call).to eq(counts)
  end
end
