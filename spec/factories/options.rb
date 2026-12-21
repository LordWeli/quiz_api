FactoryBot.define do
  factory :option do
    question
    body { "201" }

    trait :correct do
      correct { true }
    end
  end
end
