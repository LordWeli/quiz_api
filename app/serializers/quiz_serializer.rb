class QuizSerializer < ApplicationSerializer
  attributes :id, :title, :description

  many :questions, resource: QuestionSerializer
end
