require "rails_helper"

RSpec.describe "POST /users", type: :request do
  let(:json) { response.parsed_body }

  it "creates the user and returns only id, name and email" do
    post "/users", params: { user: { name: "Ana Souza", email: "Ana@Example.com" } }, as: :json

    expect(response).to have_http_status(:created)
    expect(json).to eq("id" => User.last.id, "name" => "Ana Souza", "email" => "ana@example.com")
    expect(User.last).to have_attributes(name: "Ana Souza", email: "ana@example.com")
  end

  it "ignores keys outside the contract" do
    post "/users", params: { user: { id: 987_654, name: "Ana", email: "ana@example.com", admin: true } }, as: :json

    expect(response).to have_http_status(:created)
    expect(json["id"]).not_to eq(987_654)
  end

  describe "with invalid data" do
    before { create(:user, email: "taken@example.com") }

    {
      "a taken email" => [ { name: "Ana", email: "taken@example.com" }, "email", "has already been taken" ],
      "a taken email in another case" => [ { name: "Ana", email: "TAKEN@Example.com" }, "email", "has already been taken" ],
      "an invalid email" => [ { name: "Ana", email: "ana" }, "email", "is invalid" ],
      "no email" => [ { name: "Ana" }, "email", "can't be blank" ],
      "no name" => [ { email: "ana@example.com" }, "name", "can't be blank" ]
    }.each do |description, (attributes, path, message)|
      it "returns 422 for #{description}" do
        expect { post "/users", params: { user: attributes }, as: :json }.not_to change(User, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(json).to eq(
          "error" => {
            "code" => "validation_failed",
            "message" => "User is invalid",
            "details" => [ { "path" => path, "message" => message } ]
          }
        )
      end
    end

    it "returns 422 with every problem for an empty user" do
      post "/users", params: { user: {} }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]["details"].pluck("path")).to eq(%w[name email])
    end

    it "returns 422 when only the database sees that the email is taken" do
      allow_any_instance_of(User).to receive(:save).and_raise(ActiveRecord::RecordNotUnique)

      post "/users", params: { user: { name: "Ana", email: "ana@example.com" } }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]["details"]).to eq([ { "path" => "email", "message" => "has already been taken" } ])
    end
  end

  it "returns 400 without the user key" do
    post "/users", params: { name: "Ana", email: "ana@example.com" }, as: :json

    expect(response).to have_http_status(:bad_request)
    expect(json).to eq("error" => { "code" => "bad_request", "message" => "Missing or invalid parameter: user" })
  end
end
