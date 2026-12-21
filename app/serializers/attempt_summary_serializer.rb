# One line of a user's history, without the results per question.
class AttemptSummarySerializer < FinishedAttemptSerializer
  attributes :id, :quiz, :started_at, :finished_at, :score, :performance_message, :notification_status
end
