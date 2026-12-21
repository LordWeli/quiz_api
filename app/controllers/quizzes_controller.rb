class QuizzesController < ApplicationController
  include Pagination

  def index
    quizzes, meta = paginate(Quiz.order(:id))
    questions_counts = Question.where(quiz_id: quizzes.map(&:id)).group(:quiz_id).count

    render json: { data: QuizSummarySerializer.new(quizzes, params: { questions_counts: }).to_h, meta: meta }
  end

  def show
    quiz = Quiz.includes(questions: :options).find(params[:id])

    render json: QuizSerializer.new(quiz).to_h
  end

  def create
    result = Quizzes::Create.call(quiz_params)

    if result.success?
      render json: QuizSerializer.new(result.quiz).to_h, status: :created, location: quiz_path(result.quiz)
    else
      render_validation_errors(message: "Quiz is invalid", details: result.errors)
    end
  end

  private

  def quiz_params
    object_param(:quiz)
      .permit(:title, :description, questions: [ :body, :explanation, options: [ :body, :correct ] ]).to_h
  end
end
