require "rails_helper"
require "active_record/testing/query_assertions"

RSpec.describe "GET /attempts/:id", type: :request do
  include ActiveRecord::Assertions::QueryAssertions

  let(:json) { response.parsed_body }
  let(:answer_key) { /"(correct|correct_option_id|explanation)"\s*:/ }
  let(:user) { create(:user) }
  let(:quiz) { create(:quiz, title: "HTTP") }
  let!(:second_question) { create(:question, quiz: quiz, body: "Second", explanation: "Because 2", position: 2) }
  let!(:first_question) { create(:question, quiz: quiz, body: "First", explanation: "Because 1", position: 1) }
  let!(:first_right) { create(:option, :correct, question: first_question, body: "A") }
  let!(:second_wrong) { create(:option, question: second_question, body: "B") }
  let!(:second_right) { create(:option, :correct, question: second_question, body: "C") }
  let(:started_at) { Time.utc(2026, 12, 21, 19, 50) }

  describe "in progress" do
    let(:attempt) { create(:attempt, :in_progress, user: user, quiz: quiz, started_at: started_at) }

    it "returns the questions to answer, without the answer key" do
      get "/attempts/#{attempt.id}?user_id=#{user.id}"

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to match(answer_key)
      expect(json).to eq(
        "id" => attempt.id,
        "status" => "in_progress",
        "quiz_id" => quiz.id,
        "user_id" => user.id,
        "started_at" => "2026-12-21T19:50:00Z",
        "questions" => [
          {
            "id" => first_question.id,
            "body" => "First",
            "position" => 1,
            "options" => [ { "id" => first_right.id, "body" => "A" } ]
          },
          {
            "id" => second_question.id,
            "body" => "Second",
            "position" => 2,
            "options" => [ { "id" => second_wrong.id, "body" => "B" }, { "id" => second_right.id, "body" => "C" } ]
          }
        ]
      )
    end

    it "ignores parameters that ask for the answers" do
      get "/attempts/#{attempt.id}",
        params: { user_id: user.id, status: "finished", finished_at: "2026-12-21", results: true, include: "correct,explanation" }

      expect(json["status"]).to eq("in_progress")
      expect(response.body).not_to match(answer_key)
    end
  end

  describe "finished" do
    let(:attempt) do
      create(:attempt, :finished, user: user, quiz: quiz, started_at: started_at,
        selected_options: [ first_right, second_wrong ])
    end

    it "returns the full result" do
      get "/attempts/#{attempt.id}?user_id=#{user.id}"

      expect(response).to have_http_status(:ok)
      expect(json).to eq(
        "id" => attempt.id,
        "status" => "finished",
        "quiz" => { "id" => quiz.id, "title" => "HTTP" },
        "user_id" => user.id,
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

    it "shows the stored score instead of calculating it again" do
      attempt.update!(correct_count: 9, total_questions: 10)

      get "/attempts/#{attempt.id}?user_id=#{user.id}"

      expect(json["score"]).to eq("correct" => 9, "total" => 10, "percentage" => 90.0)
    end

    %w[sent failed].each do |status|
      it "shows the notification as #{status} once it is stored" do
        attempt.update!(notification_status: status)

        get "/attempts/#{attempt.id}?user_id=#{user.id}"

        expect(json["notification_status"]).to eq(status)
      end
    end
  end

  it "shows the answer key only after the attempt is submitted" do
    attempt = create(:attempt, :in_progress, user: user, quiz: quiz)

    get "/attempts/#{attempt.id}?user_id=#{user.id}"
    expect(response.body).not_to match(answer_key)

    post "/attempts/#{attempt.id}/submit",
      params: { user_id: user.id, answers: [ { question_id: first_question.id, option_id: first_right.id } ] }, as: :json
    submit_body = response.body

    get "/attempts/#{attempt.id}?user_id=#{user.id}"
    expect(response.body).to eq(submit_body)
    expect(json["results"].pluck("correct_option_id", "explanation")).to eq(
      [ [ first_right.id, "Because 1" ], [ second_right.id, "Because 2" ] ]
    )
  end

  it "keeps retakes separate" do
    first = create(:attempt, :finished, user: user, quiz: quiz, selected_options: [ second_wrong ])
    retake = create(:attempt, :finished, user: user, quiz: quiz, selected_options: [ first_right, second_right ])

    results = [ first, retake, first ].map do |attempt|
      get "/attempts/#{attempt.id}?user_id=#{user.id}"
      body = response.parsed_body
      [ body["id"], body["score"]["correct"], body["results"].pluck("selected_option_id") ]
    end

    expect(results).to eq(
      [
        [ first.id, 0, [ nil, second_wrong.id ] ],
        [ retake.id, 2, [ first_right.id, second_right.id ] ],
        [ first.id, 0, [ nil, second_wrong.id ] ]
      ]
    )
  end

  %i[in_progress finished].each do |state|
    it "runs 5 queries for an attempt #{state.to_s.humanize(capitalize: false)}" do
      attempt = create(:attempt, state, user: user, quiz: quiz)

      assert_queries_count(5) { get "/attempts/#{attempt.id}?user_id=#{user.id}" }
    end
  end

  %i[in_progress finished].each do |state|
    it "returns 404 for an attempt #{state} of another user, as if it did not exist" do
      attempt = create(:attempt, state, quiz: quiz)

      get "/attempts/#{attempt.id}?user_id=#{user.id}"

      expect(response).to have_http_status(:not_found)
      expect(json).to eq("error" => { "code" => "not_found", "message" => "Attempt not found" })
    end
  end

  it "returns 400 without the user who is asking" do
    attempt = create(:attempt, :finished, quiz: quiz)

    get "/attempts/#{attempt.id}"

    expect(response).to have_http_status(:bad_request)
    expect(json).to eq("error" => { "code" => "bad_request", "message" => "Missing or invalid parameter: user_id" })
  end

  it "returns 404 for an unknown attempt" do
    get "/attempts/0?user_id=#{user.id}"

    expect(response).to have_http_status(:not_found)
    expect(json).to eq("error" => { "code" => "not_found", "message" => "Attempt not found" })
  end
end
