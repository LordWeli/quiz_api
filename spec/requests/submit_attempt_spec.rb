require "rails_helper"
require "active_record/testing/query_assertions"

RSpec.describe "POST /attempts/:id/submit", type: :request do
  include ActiveRecord::Assertions::QueryAssertions

  let(:json) { response.parsed_body }
  let(:quiz) { create(:quiz, title: "HTTP") }
  let(:attempt) { create(:attempt, quiz: quiz, started_at: Time.utc(2026, 12, 21, 19, 50)) }
  let!(:second_question) { create(:question, quiz: quiz, body: "Second", explanation: "Because 2", position: 2) }
  let!(:first_question) { create(:question, quiz: quiz, body: "First", explanation: "Because 1", position: 1) }
  let!(:first_right) { create(:option, :correct, question: first_question) }
  let!(:second_wrong) { create(:option, question: second_question) }
  let!(:second_right) { create(:option, :correct, question: second_question) }
  let(:answers) do
    [
      { question_id: second_question.id, option_id: second_wrong.id },
      { question_id: first_question.id, option_id: first_right.id }
    ]
  end

  it "returns the full result, with the questions by position" do
    travel_to(Time.utc(2026, 12, 21, 19, 58)) do
      post "/attempts/#{attempt.id}/submit", params: { user_id: attempt.user_id, answers: answers }, as: :json
    end

    expect(response).to have_http_status(:ok)
    expect(json).to eq(
      "id" => attempt.id,
      "status" => "finished",
      "quiz" => { "id" => quiz.id, "title" => "HTTP" },
      "user_id" => attempt.user_id,
      "started_at" => "2026-12-21T19:50:00Z",
      "finished_at" => "2026-12-21T19:58:00Z",
      "score" => { "correct" => 1, "total" => 2, "percentage" => 50.0 },
      "performance_message" => "Good result! You are on the right track.",
      "notification_status" => "pending",
      "results" => [
        {
          "question_id" => first_question.id,
          "position" => 1,
          "body" => "First",
          "selected_option_id" => first_right.id,
          "correct_option_id" => first_right.id,
          "correct" => true,
          "explanation" => "Because 1"
        },
        {
          "question_id" => second_question.id,
          "position" => 2,
          "body" => "Second",
          "selected_option_id" => second_wrong.id,
          "correct_option_id" => second_right.id,
          "correct" => false,
          "explanation" => "Because 2"
        }
      ]
    )
  end

  it "accepts an empty list of answers" do
    post "/attempts/#{attempt.id}/submit", params: { user_id: attempt.user_id, answers: [] }, as: :json

    expect(response).to have_http_status(:ok)
    expect(json["score"]).to eq("correct" => 0, "total" => 2, "percentage" => 0.0)
    expect(json["results"].pluck("selected_option_id", "correct")).to eq([ [ nil, false ], [ nil, false ] ])
  end

  it "loads the options once for scoring and rendering" do
    path = "/attempts/#{attempt.id}/submit"
    answers

    assert_queries_match(/FROM "options"/, count: 1) { post path, params: { user_id: attempt.user_id, answers: answers }, as: :json }
  end

  it "returns 409 for a second submit" do
    2.times { post "/attempts/#{attempt.id}/submit", params: { user_id: attempt.user_id, answers: answers }, as: :json }

    expect(response).to have_http_status(:conflict)
    expect(json).to eq("error" => { "code" => "already_finished", "message" => "Attempt was already submitted" })
    expect(attempt.answers.count).to eq(2)
  end

  it "returns 422 with the problems by path, without the answer key" do
    answers.first[:option_id] = first_right.id

    post "/attempts/#{attempt.id}/submit", params: { user_id: attempt.user_id, answers: answers }, as: :json

    expect(response).to have_http_status(:unprocessable_content)
    expect(json).to eq(
      "error" => {
        "code" => "validation_failed",
        "message" => "Answers are invalid",
        "details" => [ { "path" => "answers[0].option_id", "message" => "does not belong to the question" } ]
      }
    )
    expect(attempt.reload.finished_at).to be_nil
  end

  it "returns 404 for an attempt of another user and changes nothing" do
    params = { user_id: create(:user).id, answers: answers }

    expect { post "/attempts/#{attempt.id}/submit", params: params, as: :json }
      .not_to change { [ Answer.count, attempt.reload.attributes ] }

    expect(response).to have_http_status(:not_found)
    expect(json).to eq("error" => { "code" => "not_found", "message" => "Attempt not found" })
    expect(SendAttemptResultEmailJob).not_to have_been_enqueued
  end

  it "returns 400 without the user who is asking, and changes nothing" do
    post "/attempts/#{attempt.id}/submit", params: { answers: answers }, as: :json

    expect(response).to have_http_status(:bad_request)
    expect(json).to eq("error" => { "code" => "bad_request", "message" => "Missing or invalid parameter: user_id" })
    expect(attempt.reload.finished_at).to be_nil
  end

  it "returns 404 for an unknown attempt" do
    post "/attempts/0/submit", params: { user_id: attempt.user_id, answers: [] }, as: :json

    expect(response).to have_http_status(:not_found)
    expect(json).to eq("error" => { "code" => "not_found", "message" => "Attempt not found" })
  end

  [ {}, { answers: nil }, { answers: "1" }, { answers: { question_id: 1 } }, { answers: [ 1 ] } ].each do |body|
    it "returns 400 for #{body.to_json}, without a list of answers" do
      post "/attempts/#{attempt.id}/submit", params: { user_id: attempt.user_id, **body }, as: :json

      expect(response).to have_http_status(:bad_request)
      expect(json).to eq(
        "error" => { "code" => "bad_request", "message" => "Missing or invalid parameter: answers" }
      )
    end
  end

  describe "rendering the result of the service" do
    it "renders a success as 200" do
      finished = build_stubbed(
        :attempt, quiz: build_stubbed(:quiz, title: "Mocked", questions: []), answers: [],
        finished_at: Time.utc(2026, 12, 21, 20), correct_count: 9, total_questions: 10, notification_status: "sent"
      )
      allow(Attempts::Finish).to receive(:call).and_return(Attempts::Finish::Result.new(attempt: finished))

      post "/attempts/#{attempt.id}/submit", params: { user_id: attempt.user_id, answers: answers }, as: :json

      expect(Attempts::Finish).to have_received(:call)
        .with(attempt: attempt, answers: answers.map(&:stringify_keys))
      expect(response).to have_http_status(:ok)
      expect(json).to include(
        "id" => finished.id,
        "score" => { "correct" => 9, "total" => 10, "percentage" => 90.0 },
        "notification_status" => "sent",
        "results" => []
      )
    end

    {
      already_finished: [ :conflict, {} ],
      validation_failed: [ :unprocessable_content, { "details" => [ { "path" => "mocked", "message" => "problem" } ] } ]
    }.each do |error, (status, extra)|
      it "renders #{error} as #{status}" do
        details = extra.fetch("details", []).map(&:symbolize_keys)
        allow(Attempts::Finish).to receive(:call)
          .and_return(Attempts::Finish::Result.new(attempt: attempt, error: error, details: details))

        post "/attempts/#{attempt.id}/submit", params: { user_id: attempt.user_id, answers: answers }, as: :json

        expect(response).to have_http_status(status)
        expect(json["error"]).to include({ "code" => error.to_s }.merge(extra))
      end
    end
  end
end
