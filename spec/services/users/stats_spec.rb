require "rails_helper"

RSpec.describe Users::Stats do
  subject(:stats) { described_class.call(user: user) }

  let(:user) { create(:user) }
  let(:http) { create(:quiz, title: "HTTP") }
  let(:sql) { create(:quiz, title: "SQL") }
  let(:finish) do
    lambda do |quiz, correct, total, owner = user|
      create(:attempt, user: owner, quiz: quiz, finished_at: Time.current, correct_count: correct, total_questions: total)
    end
  end

  it "counts every finished attempt, with the average and the best, in total and by quiz" do
    finish.call(http, 4, 5)
    finish.call(sql, 5, 5)
    finish.call(http, 3, 5)

    expect(stats).to eq(
      user_id: user.id,
      total_attempts: 3,
      average_percentage: 80.0,
      best_percentage: 100.0,
      by_quiz: [
        { quiz_id: http.id, title: "HTTP", attempts: 2, average_percentage: 70.0 },
        { quiz_id: sql.id, title: "SQL", attempts: 1, average_percentage: 100.0 }
      ]
    )
  end

  it "averages the percentage of each attempt, not the total of answers" do
    finish.call(http, 1, 1)
    finish.call(http, 1, 4)

    expect(stats[:average_percentage]).to eq(62.5)
    expect(stats[:by_quiz].first[:average_percentage]).to eq(62.5)
  end

  it "rounds only at the end" do
    # 6.25 and 0 average 3.125, shown as 3.1. Rounding 6.25 to 6.3 first would give 3.15, shown as 3.2.
    finish.call(http, 1, 16)
    finish.call(http, 0, 1)

    expect(stats).to include(average_percentage: 3.1, best_percentage: 6.3)
  end

  it "ignores open attempts and other users" do
    finish.call(http, 2, 5)
    finish.call(http, 5, 5, create(:user))
    create(:attempt, :in_progress, user: user, quiz: sql)

    expect(stats).to include(total_attempts: 1, average_percentage: 40.0, best_percentage: 40.0)
    expect(stats[:by_quiz].pluck(:quiz_id)).to eq([ http.id ])
  end

  it "returns no percentages without finished attempts" do
    create(:attempt, :in_progress, user: user)

    expect(stats).to eq(
      user_id: user.id, total_attempts: 0, average_percentage: nil, best_percentage: nil, by_quiz: []
    )
  end

  it "filters by quiz" do
    finish.call(http, 1, 5)
    finish.call(sql, 5, 5)

    filtered = described_class.call(user: user, quiz_id: http.id)

    expect(filtered).to include(total_attempts: 1, average_percentage: 20.0, best_percentage: 20.0)
    expect(filtered[:by_quiz].pluck(:quiz_id)).to eq([ http.id ])
  end

  [ [ 0, 0 ], [ 0, 5 ], [ 1, 16 ], [ 5, 7 ], [ 2, 3 ], [ 7, 2000 ], [ 1999, 2500 ], [ 5, 5 ] ].each do |correct, total|
    it "agrees with Attempt#percentage for #{correct} of #{total}" do
      attempt = finish.call(http, correct, total)

      expect(stats).to include(average_percentage: attempt.percentage, best_percentage: attempt.percentage)
      expect(stats[:by_quiz].first[:average_percentage]).to eq(attempt.percentage)
    end
  end
end
