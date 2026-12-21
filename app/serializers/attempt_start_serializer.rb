# The attempt is still open: its questions must never include the answer key.
class AttemptStartSerializer < ApplicationSerializer
  attributes :id, :status, :quiz_id, :user_id

  attribute :started_at do |attempt|
    attempt.started_at.utc.iso8601
  end

  many :questions, source: proc { quiz.questions }, resource: QuestionSerializer
end
