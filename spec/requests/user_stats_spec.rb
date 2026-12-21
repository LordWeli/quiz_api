require "rails_helper"

RSpec.describe "GET /users/:id/stats", type: :request do
  let(:json) { response.parsed_body }
  let(:user) { create(:user) }
  let(:http) { create(:quiz, title: "HTTP") }
  let(:sql) { create(:quiz, title: "SQL") }

  before do
    [ [ http, 3 ], [ http, 4 ], [ sql, 5 ] ].each do |quiz, correct_count|
      create(:attempt, user: user, quiz: quiz, finished_at: Time.current, correct_count: correct_count, total_questions: 5)
    end
  end

  it "returns the statistics of the user" do
    get "/users/#{user.id}/stats", params: { user_id: user.id }

    expect(response).to have_http_status(:ok)
    expect(json).to eq(
      "user_id" => user.id,
      "total_attempts" => 3,
      "average_percentage" => 80.0,
      "best_percentage" => 100.0,
      "by_quiz" => [
        { "quiz_id" => http.id, "title" => "HTTP", "attempts" => 2, "average_percentage" => 70.0 },
        { "quiz_id" => sql.id, "title" => "SQL", "attempts" => 1, "average_percentage" => 100.0 }
      ]
    )
  end

  it "filters by quiz" do
    get "/users/#{user.id}/stats", params: { user_id: user.id, quiz_id: http.id }

    expect(json).to include("total_attempts" => 2, "average_percentage" => 70.0, "best_percentage" => 80.0)
    expect(json["by_quiz"].pluck("quiz_id")).to eq([ http.id ])
  end

  it "returns empty statistics for an unknown quiz" do
    get "/users/#{user.id}/stats", params: { user_id: user.id, quiz_id: 0 }

    expect(response).to have_http_status(:ok)
    expect(json).to eq(
      "user_id" => user.id, "total_attempts" => 0, "average_percentage" => nil, "best_percentage" => nil, "by_quiz" => []
    )
  end

  it "returns 404 for another user, as if they did not exist" do
    get "/users/#{create(:user).id}/stats", params: { user_id: user.id }

    expect(response).to have_http_status(:not_found)
    expect(json).to eq("error" => { "code" => "not_found", "message" => "User not found" })
  end

  it "returns 400 without the user who is asking" do
    get "/users/#{user.id}/stats"

    expect(response).to have_http_status(:bad_request)
    expect(json).to eq("error" => { "code" => "bad_request", "message" => "Missing or invalid parameter: user_id" })
  end

  it "returns 404 for an unknown user" do
    get "/users/0/stats", params: { user_id: user.id }

    expect(response).to have_http_status(:not_found)
    expect(json).to eq("error" => { "code" => "not_found", "message" => "User not found" })
  end

  it "renders the hash returned by the service" do
    allow(Users::Stats).to receive(:call).and_return({ user_id: 1, total_attempts: 99, by_quiz: [] })

    get "/users/#{user.id}/stats", params: { user_id: user.id, quiz_id: "7" }

    expect(Users::Stats).to have_received(:call).with(user: user, quiz_id: "7")
    expect(json).to eq("user_id" => 1, "total_attempts" => 99, "by_quiz" => [])
  end
end
