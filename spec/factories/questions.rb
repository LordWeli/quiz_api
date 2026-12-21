FactoryBot.define do
  factory :question do
    quiz
    body { "Which status code means Created?" }
    explanation { "201 means a resource was created." }
    sequence(:position)
  end
end
