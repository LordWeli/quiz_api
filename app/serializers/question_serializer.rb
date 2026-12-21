# Used before an attempt is finished: must never include `explanation`.
class QuestionSerializer < ApplicationSerializer
  attributes :id, :body, :position

  many :options, resource: OptionSerializer
end
