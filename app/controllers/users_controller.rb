class UsersController < ApplicationController
  include Pagination

  def create
    user = User.new(user_params)

    if save(user)
      render json: UserSerializer.new(user).to_h, status: :created
    else
      details = user.errors.map { |error| { path: error.attribute.to_s, message: error.message } }
      render_validation_errors(message: "User is invalid", details: details)
    end
  end

  def attempts
    history = own_user.attempts.finished.for_quiz(quiz_id_param)
      .includes(:quiz).order(finished_at: :desc, id: :desc)
    attempts, meta = paginate(history)

    render json: { data: AttemptSummarySerializer.new(attempts).to_h, meta: meta }
  end

  def stats
    render json: Users::Stats.call(user: own_user, quiz_id: quiz_id_param)
  end

  private

  # Another user is not found, like one that does not exist.
  def own_user
    User.where(id: requester_id).find(params[:id])
  end

  # As text, so that a list or an object in the parameter matches no quiz.
  def quiz_id_param
    params[:quiz_id].to_s
  end

  # Two simultaneous requests can both pass the validation; the unique index then refuses the second.
  def save(user)
    user.save
  rescue ActiveRecord::RecordNotUnique
    user.errors.add(:email, :taken)
    false
  end

  def user_params
    object_param(:user).permit(:name, :email)
  end
end
