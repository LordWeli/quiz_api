# Fields shared by the serializers of finished attempts. It refuses an attempt that is still open.
class FinishedAttemptSerializer < ApplicationSerializer
  def initialize(attempt, **options)
    Array(attempt).each do |record|
      raise ArgumentError, "attempt #{record.id} is not finished" unless record.finished?
    end

    super
  end

  def quiz(attempt)
    { id: attempt.quiz.id, title: attempt.quiz.title }
  end

  def started_at(attempt)
    attempt.started_at.utc.iso8601
  end

  def finished_at(attempt)
    attempt.finished_at.utc.iso8601
  end

  def score(attempt)
    { correct: attempt.correct_count, total: attempt.total_questions, percentage: attempt.percentage }
  end
end
