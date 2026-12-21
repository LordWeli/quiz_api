# Expects `params[:questions_counts]`, a hash of quiz id to number of questions.
class QuizSummarySerializer < ApplicationSerializer
  attributes :id, :title, :description

  attribute :questions_count do |quiz|
    params.fetch(:questions_counts).fetch(quiz.id, 0)
  end
end
