module Users
  # Statistics of a user's finished attempts, calculated by the database.
  class Stats
    AVERAGE = Arel.sql("AVG(#{Attempt::PERCENTAGE_SQL})")
    BEST = Arel.sql("MAX(#{Attempt::PERCENTAGE_SQL})")
    COUNT = Arel.sql("COUNT(*)")

    def self.call(user:, quiz_id: nil)
      new(user, quiz_id).call
    end

    def initialize(user, quiz_id)
      @user = user
      @attempts = user.attempts.finished.for_quiz(quiz_id)
    end

    def call
      total, average, best = attempts.pick(COUNT, AVERAGE, BEST)

      {
        user_id: user.id,
        total_attempts: total,
        average_percentage: rounded(average),
        best_percentage: rounded(best),
        by_quiz: by_quiz
      }
    end

    private

    attr_reader :user, :attempts

    def by_quiz
      rows = attempts.joins(:quiz).group("quizzes.id", "quizzes.title").order("quizzes.id")
        .pluck("quizzes.id", "quizzes.title", COUNT, AVERAGE)

      rows.map do |quiz_id, title, count, average|
        { quiz_id: quiz_id, title: title, attempts: count, average_percentage: rounded(average) }
      end
    end

    def rounded(percentage)
      percentage&.round(1)&.to_f
    end
  end
end
