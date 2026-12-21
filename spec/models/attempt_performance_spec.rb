require "rails_helper"

RSpec.describe Attempt do
  subject(:attempt) { build_stubbed(:attempt, correct_count: correct_count, total_questions: total_questions) }

  excellent = "Excellent! You know this topic well."
  good = "Good result! You are on the right track."
  keep_studying = "Keep studying. Review the explanations and try again."

  [
    [ 5, 5, 100.0, excellent ],
    [ 80, 100, 80.0, excellent ],
    [ 4, 5, 80.0, excellent ],
    [ 1999, 2500, 80.0, good ], # 79.96%: displayed as 80.0, but below the highest band
    [ 79, 100, 79.0, good ],
    [ 5, 7, 71.4, good ],
    [ 1, 2, 50.0, good ],
    [ 49, 100, 49.0, keep_studying ],
    [ 3, 7, 42.9, keep_studying ],
    [ 2, 7, 28.6, keep_studying ],
    [ 0, 5, 0.0, keep_studying ],
    [ 0, 0, 0.0, keep_studying ]
  ].each do |correct_count, total_questions, percentage, message|
    context "with #{correct_count} of #{total_questions} correct" do
      let(:correct_count) { correct_count }
      let(:total_questions) { total_questions }

      it "has a percentage of #{percentage}" do
        expect(attempt.percentage).to eq(percentage)
      end

      it "says #{message.inspect}" do
        expect(attempt.performance_message).to eq(message)
      end
    end
  end

  [ [ nil, nil ], [ nil, 5 ], [ 5, nil ] ].each do |correct_count, total_questions|
    context "when unfinished, with #{correct_count.inspect} of #{total_questions.inspect}" do
      let(:correct_count) { correct_count }
      let(:total_questions) { total_questions }

      it "has no percentage and no message" do
        expect(attempt).to have_attributes(percentage: nil, performance_message: nil)
      end
    end
  end

  it "defines the bands in a frozen constant" do
    expect(described_class::PERFORMANCE_BANDS).to be_frozen.and all(be_frozen)
  end
end
