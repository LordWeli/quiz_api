class AttemptsController < ApplicationController
  def show
    attempt = own_attempts.includes(:answers, quiz: { questions: :options }).find(params[:id])
    # Only the stored state decides whether the answer key is shown, never the request.
    serializer = attempt.finished? ? AttemptResultSerializer : AttemptStartSerializer

    render json: serializer.new(attempt).to_h
  end

  def create
    user_id = requester_id
    quiz = Quiz.includes(questions: :options).find(params[:quiz_id])
    attempt = Attempts::Start.call(user: User.find(user_id), quiz: quiz)

    render json: AttemptStartSerializer.new(attempt).to_h, status: :created, location: attempt_path(attempt)
  end

  def submit
    answers = answers_param
    result = Attempts::Finish.call(attempt: own_attempts.find(params[:id]), answers: answers)

    case result.error
    when nil
      render json: AttemptResultSerializer.new(result.attempt).to_h
    when :already_finished
      render_error(status: :conflict, code: "already_finished", message: "Attempt was already submitted")
    when :validation_failed
      render_validation_errors(message: "Answers are invalid", details: result.details)
    end
  end

  private

  # An attempt of another user is not found, like one that does not exist.
  def own_attempts
    Attempt.where(user_id: requester_id)
  end

  # Refuses items that are not objects instead of dropping them, which would lose an answer silently.
  def answers_param
    answers = params[:answers]
    valid = answers.is_a?(Array) && answers.all?(ActionController::Parameters)
    raise ActionController::ParameterMissing.new(:answers) unless valid

    answers.map { |answer| answer.permit(:question_id, :option_id).to_h }
  end
end
