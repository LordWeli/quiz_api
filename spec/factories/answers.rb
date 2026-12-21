FactoryBot.define do
  factory :answer do
    attempt
    question { association :question, quiz: attempt.quiz }
    option { association :option, question: question }
  end
end
