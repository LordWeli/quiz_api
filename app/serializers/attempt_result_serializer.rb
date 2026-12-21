# Includes the answer key: FinishedAttemptSerializer refuses an attempt that is still open.
class AttemptResultSerializer < FinishedAttemptSerializer
  attributes :id, :status, :quiz, :user_id, :started_at, :finished_at, :score, :performance_message,
    :notification_status, :results

  def results(attempt)
    selected_options = attempt.answers.to_h { |answer| [ answer.question_id, answer.option_id ] }

    attempt.quiz.questions.map do |question|
      QuestionResultSerializer.new(question, params: { selected_option_id: selected_options[question.id] }).to_h
    end
  end
end
