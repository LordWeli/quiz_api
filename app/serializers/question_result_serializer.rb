# Includes the answer key: only for finished attempts, through AttemptResultSerializer.
# Expects `params[:selected_option_id]`, nil when the question was not answered.
class QuestionResultSerializer < ApplicationSerializer
  attribute :question_id, &:id

  attributes :position, :body

  attribute :selected_option_id do
    params.fetch(:selected_option_id)
  end

  attribute :correct_option_id do |question|
    correct_option_id(question)
  end

  attribute :correct do |question|
    selected = params.fetch(:selected_option_id)
    selected.present? && selected == correct_option_id(question)
  end

  attributes :explanation

  def correct_option_id(question)
    question.options.find(&:correct)&.id
  end
end
