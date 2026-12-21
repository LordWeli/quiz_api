module Quizzes
  # Creates a quiz with its questions and options, or nothing at all.
  class Create
    QUESTIONS_RANGE = 1..50
    OPTIONS_RANGE = 2..6

    Result = Data.define(:success, :quiz, :errors) do
      alias_method :success?, :success
    end

    def self.call(input)
      new(input).call
    end

    def initialize(input)
      @input = input.with_indifferent_access
    end

    def call
      errors = validation_errors
      return Result.new(success: false, quiz: nil, errors: errors) if errors.any?

      quiz = build_quiz
      # Saves the questions and options too, all in one transaction.
      quiz.save!

      Result.new(success: true, quiz: quiz, errors: [])
    end

    private

    attr_reader :input

    def validation_errors
      questions = list(input[:questions])

      [
        *blank_errors(input, :title),
        *size_errors(questions, QUESTIONS_RANGE, path: "questions"),
        *questions.flat_map.with_index { |question, index| question_errors(question, "questions[#{index}]") }
      ]
    end

    def question_errors(question, path)
      options = list(question[:options])
      options_path = "#{path}.options"

      [
        *blank_errors(question, :body, :explanation, path: path),
        *size_errors(options, OPTIONS_RANGE, path: options_path),
        *correct_option_errors(options, path: options_path),
        *options.flat_map.with_index { |option, index| blank_errors(option, :body, path: "#{options_path}[#{index}]") }
      ]
    end

    def blank_errors(attributes, *fields, path: nil)
      fields.select { |field| attributes[field].blank? }
        .map { |field| { path: [ path, field ].compact.join("."), message: "can't be blank" } }
    end

    def size_errors(items, range, path:)
      return [] if range.cover?(items.size)

      [ { path: path, message: "must have between #{range.min} and #{range.max} items" } ]
    end

    def correct_option_errors(options, path:)
      return [] if options.one? { |option| correct?(option) }

      [ { path: path, message: "must have exactly one correct option" } ]
    end

    def build_quiz
      Quiz.new(input.slice(:title, :description)).tap do |quiz|
        input[:questions].each.with_index(1) do |attributes, position|
          question = quiz.questions.build(attributes.slice(:body, :explanation).merge(position: position))

          attributes[:options].each do |option|
            question.options.build(body: option[:body], correct: correct?(option))
          end
        end
      end
    end

    # A missing or null `correct` means false.
    def correct?(option)
      ActiveModel::Type::Boolean.new.cast(option[:correct]) || false
    end

    def list(value)
      value.is_a?(Array) ? value : []
    end
  end
end
