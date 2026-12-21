class Answer < ApplicationRecord
  belongs_to :attempt
  belongs_to :question
  belongs_to :option

  validate :option_belongs_to_question
  validate :question_belongs_to_attempt_quiz

  private

  def option_belongs_to_question
    return if option.nil? || question.nil?

    errors.add(:option, "must belong to the question") if option.question != question
  end

  def question_belongs_to_attempt_quiz
    return if question.nil? || attempt.nil?

    errors.add(:question, "must belong to the attempt's quiz") if question.quiz != attempt.quiz
  end
end
