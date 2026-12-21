class Attempt < ApplicationRecord
  # From the highest band to the lowest: the first one whose minimum percentage is reached wins.
  PERFORMANCE_BANDS = [
    { minimum: 80, message: "Excellent! You know this topic well." },
    { minimum: 50, message: "Good result! You are on the right track." },
    { minimum: 0, message: "Keep studying. Review the explanations and try again." }
  ].each(&:freeze).freeze

  # The same calculation as `percentage`, before rounding, for aggregate queries.
  PERCENTAGE_SQL = "COALESCE(attempts.correct_count * 100.0 / NULLIF(attempts.total_questions, 0), 0)".freeze

  belongs_to :user
  belongs_to :quiz
  has_many :answers

  enum :notification_status, { pending: "pending", sent: "sent", failed: "failed" }, prefix: :notification

  validates :started_at, presence: true

  scope :finished, -> { where.not(finished_at: nil) }
  scope :for_quiz, ->(quiz_id) { where(quiz_id: quiz_id) if quiz_id.present? }

  def finished?
    finished_at.present?
  end

  def status
    finished? ? "finished" : "in_progress"
  end

  # Rounded for display. Keep it equal to PERCENTAGE_SQL. Use `performance_message` to judge the result.
  def percentage
    return unless scored?
    return 0.0 if total_questions.zero?

    (correct_count * 100.0 / total_questions).round(1)
  end

  def performance_message
    return unless scored?

    performance_band[:message]
  end

  private

  def scored?
    !correct_count.nil? && !total_questions.nil?
  end

  # Compares integers, so that 79.96% does not reach the 80% band by rounding.
  def performance_band
    # Without questions, 0 >= 0 would match the highest band.
    return PERFORMANCE_BANDS.last if total_questions.zero?

    PERFORMANCE_BANDS.find { |band| correct_count * 100 >= band[:minimum] * total_questions }
  end
end
