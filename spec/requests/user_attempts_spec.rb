require "rails_helper"
require "active_record/testing/query_assertions"

RSpec.describe "GET /users/:id/attempts", type: :request do
  include ActiveRecord::Assertions::QueryAssertions

  let(:json) { response.parsed_body }
  let(:user) { create(:user) }
  let(:quiz) { create(:quiz, title: "HTTP") }
  let(:finished_at) { Time.utc(2026, 12, 21, 20) }
  let!(:oldest) do
    create(:attempt, user: user, quiz: quiz, started_at: finished_at - 3.hours, finished_at: finished_at - 2.hours,
      correct_count: 1, total_questions: 5, notification_status: "failed")
  end
  let!(:newest) do
    create(:attempt, user: user, quiz: quiz, started_at: finished_at - 5.hours, finished_at: finished_at,
      correct_count: 4, total_questions: 5, notification_status: "sent")
  end
  let!(:same_time_as_newest) do
    create(:attempt, user: user, quiz: quiz, started_at: finished_at - 1.hour, finished_at: finished_at,
      correct_count: 3, total_questions: 5, notification_status: "pending")
  end

  it "returns every retake, newest first, each with its own score" do
    get "/users/#{user.id}/attempts", params: { user_id: user.id }

    expect(response).to have_http_status(:ok)
    expect(json["meta"]).to eq("page" => 1, "per_page" => 20, "total" => 3)
    expect(json["data"].map { |item| [ item["id"], item["score"]["correct"] ] }).to eq(
      [ [ same_time_as_newest.id, 3 ], [ newest.id, 4 ], [ oldest.id, 1 ] ]
    )
    expect(json["data"].second).to eq(
      "id" => newest.id,
      "quiz" => { "id" => quiz.id, "title" => "HTTP" },
      "started_at" => "2026-12-21T15:00:00Z",
      "finished_at" => "2026-12-21T20:00:00Z",
      "score" => { "correct" => 4, "total" => 5, "percentage" => 80.0 },
      "performance_message" => "Excellent! You know this topic well.",
      "notification_status" => "sent"
    )
  end

  it "does not list open attempts or attempts of other users" do
    create(:attempt, :in_progress, user: user, quiz: quiz)
    create(:attempt, :finished, quiz: quiz)

    get "/users/#{user.id}/attempts", params: { user_id: user.id }

    expect(json["data"].pluck("id")).to contain_exactly(oldest.id, newest.id, same_time_as_newest.id)
  end

  describe "the quiz_id filter" do
    let!(:other_quiz_attempt) { create(:attempt, :finished, user: user) }

    it "returns only the attempts of that quiz" do
      get "/users/#{user.id}/attempts", params: { user_id: user.id, quiz_id: other_quiz_attempt.quiz_id }

      expect(json["data"].pluck("id")).to eq([ other_quiz_attempt.id ])
      expect(json["meta"]["total"]).to eq(1)
    end

    [ "0", "abc", "9" * 30, [ "1" ], { "a" => "1" } ].each do |unknown|
      it "returns an empty list for #{unknown.inspect}" do
        get "/users/#{user.id}/attempts", params: { user_id: user.id, quiz_id: unknown }

        expect(response).to have_http_status(:ok)
        expect(json).to eq("data" => [], "meta" => { "page" => 1, "per_page" => 20, "total" => 0 })
      end
    end
  end

  it "paginates" do
    get "/users/#{user.id}/attempts", params: { user_id: user.id, page: 2, per_page: 2 }

    expect(json["data"].pluck("id")).to eq([ oldest.id ])
    expect(json["meta"]).to eq("page" => 2, "per_page" => 2, "total" => 3)
  end

  it "caps per_page at 100" do
    get "/users/#{user.id}/attempts", params: { user_id: user.id, per_page: 101 }

    expect(json["meta"]["per_page"]).to eq(100)
  end

  it "runs 4 queries for any number of attempts and quizzes" do
    create_list(:attempt, 2, :finished, user: user)

    assert_queries_count(4) { get "/users/#{user.id}/attempts", params: { user_id: user.id } }
  end

  it "returns 404 for another user, as if they did not exist" do
    get "/users/#{create(:user).id}/attempts", params: { user_id: user.id }

    expect(response).to have_http_status(:not_found)
    expect(json).to eq("error" => { "code" => "not_found", "message" => "User not found" })
  end

  it "returns 400 without the user who is asking" do
    get "/users/#{user.id}/attempts"

    expect(response).to have_http_status(:bad_request)
    expect(json).to eq("error" => { "code" => "bad_request", "message" => "Missing or invalid parameter: user_id" })
  end

  it "returns 404 for an unknown user" do
    get "/users/0/attempts", params: { user_id: user.id }

    expect(response).to have_http_status(:not_found)
    expect(json).to eq("error" => { "code" => "not_found", "message" => "User not found" })
  end
end
