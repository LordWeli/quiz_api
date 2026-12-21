require "rails_helper"

RSpec.describe "POST /quizzes", type: :request do
  let(:json) { response.parsed_body }
  let(:payload) { { quiz: { title: "HTTP", description: "Codes", questions: [ question ] } } }
  let(:question) do
    {
      body: "Which status code means Created?",
      explanation: "201 means a resource was created.",
      options: [ { body: "200" }, { body: "201", correct: true } ]
    }
  end

  it "creates the quiz and returns it like GET /quizzes/:id, without the answer key" do
    post "/quizzes", params: payload, as: :json

    quiz = Quiz.last
    created_body = response.body

    expect(response).to have_http_status(:created)
    expect(response.headers["Location"]).to end_with("/quizzes/#{quiz.id}")
    expect(created_body).not_to match(/"(correct|explanation)"\s*:/)
    expect(json).to include("id" => quiz.id, "title" => "HTTP", "description" => "Codes")
    expect(json["questions"].first["options"].pluck("body")).to eq(%w[200 201])

    get response.headers["Location"]

    expect(response.body).to eq(created_body)
  end

  it "ignores keys outside the contract" do
    payload[:quiz].merge!(id: 987_654, created_at: "2000-01-01")
    question.merge!(id: 987_654, position: 9, quiz_id: 1)
    question[:options].first.merge!(id: 987_654, question_id: 1)

    post "/quizzes", params: payload, as: :json

    expect(response).to have_http_status(:created)
    expect(Quiz.last.id).not_to eq(987_654)
    expect(Quiz.last.created_at).to be > 1.day.ago
    expect(Question.pluck(:id)).not_to include(987_654)
    expect(Question.last).to have_attributes(position: 1, quiz_id: Quiz.last.id)
    expect(Option.pluck(:id)).not_to include(987_654)
  end

  it "returns 422 with the problems by path and creates nothing" do
    payload[:quiz][:title] = ""
    question[:options].last[:correct] = false

    expect { post "/quizzes", params: payload, as: :json }.not_to change(Quiz, :count)

    expect(response).to have_http_status(:unprocessable_content)
    expect(json).to eq(
      "error" => {
        "code" => "validation_failed",
        "message" => "Quiz is invalid",
        "details" => [
          { "path" => "title", "message" => "can't be blank" },
          { "path" => "questions[0].options", "message" => "must have exactly one correct option" }
        ]
      }
    )
  end

  it "returns 422 for an empty quiz" do
    post "/quizzes", params: { quiz: {} }, as: :json

    expect(response).to have_http_status(:unprocessable_content)
    expect(json["error"]["details"].pluck("path")).to eq(%w[title questions])
  end

  [ {}, { title: "HTTP" }, { quiz: nil }, { quiz: "HTTP" }, { quiz: [] } ].each do |body|
    it "returns 400 for #{body.to_json}, without a quiz object" do
      post "/quizzes", params: body, as: :json

      expect(response).to have_http_status(:bad_request)
      expect(json).to eq(
        "error" => { "code" => "bad_request", "message" => "Missing or invalid parameter: quiz" }
      )
    end
  end

  it "returns 400 for malformed JSON" do
    post "/quizzes", params: '{ "quiz": ', headers: { "CONTENT_TYPE" => "application/json" }

    expect(response).to have_http_status(:bad_request)
    expect(json).to eq("error" => { "code" => "bad_request", "message" => "Request body is not valid JSON" })
  end

  describe "rendering the result of the service" do
    it "renders a success as 201 with the location" do
      quiz = build_stubbed(:quiz, title: "Mocked", description: nil, questions: [])
      allow(Quizzes::Create).to receive(:call)
        .and_return(Quizzes::Create::Result.new(success: true, quiz: quiz, errors: []))

      post "/quizzes", params: payload, as: :json

      expect(Quizzes::Create).to have_received(:call).with(payload[:quiz].deep_stringify_keys)
      expect(response).to have_http_status(:created)
      expect(response.headers["Location"]).to end_with("/quizzes/#{quiz.id}")
      expect(json).to eq("id" => quiz.id, "title" => "Mocked", "description" => nil, "questions" => [])
    end

    it "renders a failure as 422 with its errors" do
      errors = [ { path: "questions[1].options", message: "mocked problem" } ]
      allow(Quizzes::Create).to receive(:call)
        .and_return(Quizzes::Create::Result.new(success: false, quiz: nil, errors: errors))

      post "/quizzes", params: payload, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to eq(
        "code" => "validation_failed",
        "message" => "Quiz is invalid",
        "details" => [ { "path" => "questions[1].options", "message" => "mocked problem" } ]
      )
    end
  end
end
