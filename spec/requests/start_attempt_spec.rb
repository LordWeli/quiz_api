require "rails_helper"

RSpec.describe "POST /quizzes/:quiz_id/attempts", type: :request do
  let(:json) { response.parsed_body }
  let(:user) { create(:user) }
  let(:quiz) { create(:quiz) }
  let!(:second_question) { create(:question, quiz: quiz, body: "Second", position: 2) }
  let!(:first_question) { create(:question, quiz: quiz, body: "First", position: 1) }
  let!(:option) { create(:option, :correct, question: first_question, body: "201") }

  it "starts an attempt and returns its questions by position, without the answer key" do
    freeze_time do
      post "/quizzes/#{quiz.id}/attempts", params: { user_id: user.id }, as: :json

      attempt = Attempt.last

      expect(response).to have_http_status(:created)
      expect(response.headers["Location"]).to end_with("/attempts/#{attempt.id}")
      expect(response.body).not_to match(/"(correct|explanation)"\s*:/)
      expect(json).to eq(
        "id" => attempt.id,
        "status" => "in_progress",
        "quiz_id" => quiz.id,
        "user_id" => user.id,
        "started_at" => Time.current.utc.iso8601,
        "questions" => [
          {
            "id" => first_question.id,
            "body" => "First",
            "position" => 1,
            "options" => [ { "id" => option.id, "body" => "201" } ]
          },
          { "id" => second_question.id, "body" => "Second", "position" => 2, "options" => [] }
        ]
      )
    end
  end

  it "returns the questions in the shape of GET /quizzes/:id" do
    post "/quizzes/#{quiz.id}/attempts", params: { user_id: user.id }, as: :json
    questions = response.parsed_body["questions"]

    get "/quizzes/#{quiz.id}"

    expect(questions).to eq(response.parsed_body["questions"])
  end

  it "creates a new attempt on each request and leaves the first one unchanged" do
    post "/quizzes/#{quiz.id}/attempts", params: { user_id: user.id }, as: :json
    first_attempt = Attempt.last

    expect { post "/quizzes/#{quiz.id}/attempts", params: { user_id: user.id }, as: :json }
      .not_to change { first_attempt.reload.attributes }

    expect(response).to have_http_status(:created)
    expect(json["id"]).not_to eq(first_attempt.id)
    expect(user.attempts.where(quiz: quiz).count).to eq(2)
  end

  it "returns 404 for an unknown user" do
    expect { post "/quizzes/#{quiz.id}/attempts", params: { user_id: 0 }, as: :json }.not_to change(Attempt, :count)

    expect(response).to have_http_status(:not_found)
    expect(json).to eq("error" => { "code" => "not_found", "message" => "User not found" })
  end

  it "returns 404 for an unknown quiz" do
    post "/quizzes/0/attempts", params: { user_id: user.id }, as: :json

    expect(response).to have_http_status(:not_found)
    expect(json).to eq("error" => { "code" => "not_found", "message" => "Quiz not found" })
  end

  [ {}, { user_id: nil }, { user_id: "" }, { user_id: [ 1 ] }, { user_id: { id: 1 } } ].each do |body|
    it "returns 400 for #{body.to_json}, without a user_id value" do
      post "/quizzes/#{quiz.id}/attempts", params: body, as: :json

      expect(response).to have_http_status(:bad_request)
      expect(json).to eq(
        "error" => { "code" => "bad_request", "message" => "Missing or invalid parameter: user_id" }
      )
    end
  end

  it "renders the attempt returned by the service" do
    mocked_quiz = build_stubbed(:quiz, questions: [])
    attempt = build_stubbed(:attempt, quiz: mocked_quiz, started_at: Time.utc(2026, 12, 21, 19, 50))
    allow(Attempts::Start).to receive(:call).and_return(attempt)

    post "/quizzes/#{quiz.id}/attempts", params: { user_id: user.id }, as: :json

    expect(Attempts::Start).to have_received(:call).with(user: user, quiz: quiz)
    expect(response).to have_http_status(:created)
    expect(response.headers["Location"]).to end_with("/attempts/#{attempt.id}")
    expect(json).to eq(
      "id" => attempt.id,
      "status" => "in_progress",
      "quiz_id" => mocked_quiz.id,
      "user_id" => attempt.user_id,
      "started_at" => "2026-12-21T19:50:00Z",
      "questions" => []
    )
  end
end
