FactoryBot.define do
  factory :attempt do
    user
    quiz
    started_at { Time.current }

    trait :in_progress do
      finished_at { nil }
    end

    # Answers every question of the quiz correctly, unless `selected_options` says otherwise.
    trait :finished do
      transient do
        selected_options { quiz.questions.map { |question| question.options.find(&:correct) } }
      end

      finished_at { started_at + 8.minutes }
      correct_count { selected_options.count(&:correct) }
      total_questions { quiz.questions.size }
      notification_status { "pending" }

      after(:create) do |attempt, evaluator|
        evaluator.selected_options.each do |option|
          create(:answer, attempt: attempt, question: option.question, option: option)
        end
      end
    end
  end
end
