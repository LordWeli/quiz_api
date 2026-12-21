require "rails_helper"
require "active_record/testing/query_assertions"

RSpec.describe "Quizzes", type: :request do
  include ActiveRecord::Assertions::QueryAssertions

  let(:json) { response.parsed_body }
  let(:answer_key) { /"(correct|explanation)"\s*:/ }

  describe "GET /quizzes" do
    it "returns an empty list when there are no quizzes" do
      get "/quizzes"

      expect(response).to have_http_status(:ok)
      expect(json).to eq("data" => [], "meta" => { "page" => 1, "per_page" => 20, "total" => 0 })
    end

    it "returns the quizzes with their number of questions" do
      http = create(:quiz, title: "HTTP", description: "Codes")
      sql = create(:quiz, title: "SQL", description: nil)
      create_list(:question, 2, quiz: http)

      get "/quizzes"

      expect(json).to eq(
        "data" => [
          { "id" => http.id, "title" => "HTTP", "description" => "Codes", "questions_count" => 2 },
          { "id" => sql.id, "title" => "SQL", "description" => nil, "questions_count" => 0 }
        ],
        "meta" => { "page" => 1, "per_page" => 20, "total" => 2 }
      )
    end

    it "does not expose the answer key" do
      create(:option, :correct)

      get "/quizzes"

      expect(json["data"].size).to eq(1)
      expect(response.body).not_to match(answer_key)
    end

    it "runs the same 3 queries for any number of quizzes" do
      create_list(:question, 3)

      assert_queries_count(3) { get "/quizzes" }
    end

    describe "pagination" do
      let!(:quizzes) { create_list(:quiz, 3) }

      it "returns the requested page" do
        get "/quizzes", params: { page: 2, per_page: 2 }

        expect(json["data"].pluck("id")).to eq([ quizzes.last.id ])
        expect(json["meta"]).to eq("page" => 2, "per_page" => 2, "total" => 3)
      end

      [ 3, 10**30 ].each do |page|
        it "returns an empty list for page #{page}, past the end" do
          get "/quizzes", params: { page: page, per_page: 2 }

          expect(response).to have_http_status(:ok)
          expect(json).to eq("data" => [], "meta" => { "page" => page, "per_page" => 2, "total" => 3 })
        end
      end

      it "accepts 100 per page and caps anything above" do
        [ 100, 101 ].each do |per_page|
          get "/quizzes", params: { per_page: per_page }

          expect(response.parsed_body["meta"]["per_page"]).to eq(100)
        end
      end

      [ "abc", "0", "-1", "1.5", "2abc", "", [ "2" ] ].each do |invalid|
        it "uses the defaults for #{invalid.inspect}" do
          get "/quizzes", params: { page: invalid, per_page: invalid }

          expect(json["data"].size).to eq(3)
          expect(json["meta"]).to eq("page" => 1, "per_page" => 20, "total" => 3)
        end
      end
    end
  end

  describe "GET /quizzes/:id" do
    let(:quiz) { create(:quiz, title: "HTTP", description: "Codes") }
    let!(:second_question) { create(:question, quiz: quiz, body: "Second", position: 2) }
    let!(:first_question) { create(:question, quiz: quiz, body: "First", position: 1) }
    let!(:wrong_option) { create(:option, question: first_question, body: "200") }
    let!(:correct_option) { create(:option, :correct, question: first_question, body: "201") }

    it "returns only the allowed fields, with questions by position and options by id" do
      wrong_option.touch

      get "/quizzes/#{quiz.id}"

      expect(response).to have_http_status(:ok)
      expect(json).to eq(
        "id" => quiz.id,
        "title" => "HTTP",
        "description" => "Codes",
        "questions" => [
          {
            "id" => first_question.id,
            "body" => "First",
            "position" => 1,
            "options" => [
              { "id" => wrong_option.id, "body" => "200" },
              { "id" => correct_option.id, "body" => "201" }
            ]
          },
          { "id" => second_question.id, "body" => "Second", "position" => 2, "options" => [] }
        ]
      )
    end

    it "does not expose the answer key" do
      get "/quizzes/#{quiz.id}"

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to match(answer_key)
    end

    it "loads questions and options in 3 queries" do
      create(:option, question: second_question)

      assert_queries_count(3) { get "/quizzes/#{quiz.id}" }
    end

    [ "0", "abc", "9" * 30 ].each do |unknown_id|
      it "returns 404 for the id #{unknown_id}" do
        get "/quizzes/#{unknown_id}"

        expect(response).to have_http_status(:not_found)
        expect(json).to eq("error" => { "code" => "not_found", "message" => "Quiz not found" })
      end
    end
  end
end
