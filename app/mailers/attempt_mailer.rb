class AttemptMailer < ApplicationMailer
  def result_summary(attempt)
    @attempt = attempt
    @user = attempt.user
    @quiz = attempt.quiz

    mail to: @user.email, subject: "Your result: #{@quiz.title}"
  end
end
