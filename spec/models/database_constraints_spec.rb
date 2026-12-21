require "rails_helper"

RSpec.describe "Database constraints" do
  {
    user: %i[name email],
    quiz: %i[title],
    question: %i[quiz_id body explanation position],
    option: %i[question_id body correct],
    attempt: %i[user_id quiz_id started_at],
    answer: %i[attempt_id question_id option_id]
  }.each do |factory_name, columns|
    columns.each do |column|
      it "refuses a null #{factory_name}.#{column}" do
        record = create(factory_name)

        expect { record.update_column(column, nil) }.to raise_error(ActiveRecord::NotNullViolation)
      end
    end
  end

  {
    question: %i[quiz_id],
    option: %i[question_id],
    attempt: %i[user_id quiz_id],
    answer: %i[attempt_id question_id option_id]
  }.each do |factory_name, columns|
    columns.each do |column|
      it "refuses a #{factory_name}.#{column} that does not exist" do
        record = create(factory_name)

        expect { record.update_column(column, 0) }.to raise_error(ActiveRecord::InvalidForeignKey)
      end
    end
  end
end
