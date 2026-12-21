module Attempts
  # Saves the answers of an open attempt, scores them and finishes it, or changes nothing at all.
  class Finish
    # `error` is nil, :already_finished or :validation_failed. `details` lists the invalid answers by path.
    Result = Data.define(:attempt, :error, :details) do
      def initialize(attempt:, error: nil, details: [])
        super
      end

      def success?
        error.nil?
      end
    end

    def self.call(attempt:, answers:)
      new(attempt, answers).call
    end

    def initialize(attempt, answers)
      @attempt = attempt
      @answers = answers.map(&:with_indifferent_access)
    end

    def call
      # Reloads the attempt with a row lock, in a transaction: a simultaneous submit waits here,
      # and then finds the attempt already finished.
      result = attempt.with_lock { attempt.finished? ? failure(:already_finished) : finish }

      # The transaction has already committed: from here on, nothing can undo the submit.
      enqueue_notification if result.success?

      result
    end

    private

    attr_reader :attempt, :answers

    def finish
      preload_quiz

      details = validation_errors
      return failure(:validation_failed, details) if details.any?

      save_answers_and_score
      Result.new(attempt: attempt)
    end

    # A failure to enqueue must not break the submit. The notification stays pending.
    def enqueue_notification
      SendAttemptResultEmailJob.perform_later(attempt.id) do |job|
        # Active Job reports some enqueue errors here instead of raising them.
        log_enqueue_failure(job.enqueue_error) unless job.successfully_enqueued?
      end
    rescue StandardError => error
      log_enqueue_failure(error)
    end

    def log_enqueue_failure(error)
      Rails.logger.error("Result e-mail of attempt #{attempt.id} was not enqueued: #{error.class}: #{error.message}")
    end

    def preload_quiz
      ActiveRecord::Associations::Preloader.new(records: [ attempt ], associations: { quiz: { questions: :options } }).call
    end

    def validation_errors
      seen = Set.new

      answers.flat_map.with_index do |answer, index|
        question = question_for(answer)
        next [ problem(index, :question_id, "does not belong to this quiz") ] if question.nil?

        [
          (problem(index, :question_id, "appears more than once") unless seen.add?(question.id)),
          (problem(index, :option_id, "does not belong to the question") if option_for(answer).nil?)
        ].compact
      end
    end

    def save_answers_and_score
      options = answers.map { |answer| option_for(answer) }

      answers.zip(options) { |answer, option| attempt.answers.create!(question: question_for(answer), option: option) }

      attempt.update!(
        correct_count: options.count(&:correct),
        total_questions: questions_by_id.size,
        finished_at: Time.current,
        notification_status: :pending
      )
    end

    def questions_by_id
      @questions_by_id ||= attempt.quiz.questions.index_by(&:id)
    end

    def question_for(answer)
      questions_by_id[integer_id(answer[:question_id])]
    end

    def option_for(answer)
      id = integer_id(answer[:option_id])
      question_for(answer).options.find { |option| option.id == id }
    end

    # Accepts 10 and "10", but not "10abc", which a plain cast would read as 10.
    def integer_id(value)
      Integer(value.to_s, 10, exception: false)
    end

    def problem(index, field, message)
      { path: "answers[#{index}].#{field}", message: message }
    end

    def failure(error, details = [])
      Result.new(attempt: attempt, error: error, details: details)
    end
  end
end
