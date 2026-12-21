require "rails_helper"

RSpec.describe "Notification of a submitted attempt", type: :request do
  include ActiveJob::TestHelper

  let(:json) { response.parsed_body }
  let(:option) { create(:option, :correct) }
  let(:attempt) { create(:attempt, :in_progress, quiz: option.question.quiz) }
  let(:answers) { [ { question_id: option.question_id, option_id: option.id } ] }
  let(:submit) { -> { post "/attempts/#{attempt.id}/submit", params: { user_id: attempt.user_id, answers: answers }, as: :json } }

  before { attempt }

  describe "enqueueing" do
    it "enqueues exactly one job, with the id of the attempt" do
      expect { submit.call }.to have_enqueued_job.once
      expect(SendAttemptResultEmailJob).to have_been_enqueued.with(attempt.id)
      expect(json["notification_status"]).to eq("pending")
    end

    it "enqueues nothing for a second submit (409)" do
      submit.call

      expect { submit.call }.not_to have_enqueued_job
      expect(response).to have_http_status(:conflict)
    end

    it "enqueues nothing for invalid answers (422)" do
      answers.first[:option_id] = 0

      expect { submit.call }.not_to have_enqueued_job
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "enqueues nothing for an unknown attempt (404)" do
      expect { post "/attempts/0/submit", params: { user_id: attempt.user_id, answers: answers }, as: :json }.not_to have_enqueued_job
      expect(response).to have_http_status(:not_found)
    end
  end

  it "shows sent after the job runs" do
    submit.call
    perform_enqueued_jobs

    get "/attempts/#{attempt.id}?user_id=#{attempt.user_id}"

    expect(json["notification_status"]).to eq("sent")
  end

  it "keeps the submit and the score when every delivery fails, and shows failed" do
    allow_any_instance_of(Mail::TestMailer).to receive(:deliver!).and_raise(MockEmailDelivery::DeliveryError)

    submit.call

    expect(response).to have_http_status(:ok)
    expect(json["score"]).to eq("correct" => 1, "total" => 1, "percentage" => 100.0)

    # Each round runs the retry scheduled by the one before.
    4.times { perform_enqueued_jobs }
    expect { perform_enqueued_jobs }.to raise_error(MockEmailDelivery::DeliveryError)

    get "/attempts/#{attempt.id}?user_id=#{attempt.user_id}"

    shown = response.parsed_body
    expect(shown).to include("status" => "finished", "notification_status" => "failed")
    expect(shown["score"]).to eq("correct" => 1, "total" => 1, "percentage" => 100.0)
  end

  describe "when enqueueing fails" do
    before { allow(Rails.logger).to receive(:error) }

    {
      "perform_later raises" =>
        -> { allow(SendAttemptResultEmailJob).to receive(:perform_later).and_raise(ActiveRecord::ConnectionNotEstablished) },
      "Active Job reports the error without raising it" =>
        -> { allow(ActiveJob::Base.queue_adapter).to receive(:enqueue).and_raise(ActiveJob::EnqueueError) }
    }.each do |description, failure|
      it "keeps the submit, logs and stays pending when #{description}" do
        instance_exec(&failure)

        submit.call

        expect(response).to have_http_status(:ok)
        expect(json).to include("status" => "finished", "notification_status" => "pending")
        expect(attempt.reload).to have_attributes(correct_count: 1, total_questions: 1, notification_status: "pending")
        expect(Rails.logger).to have_received(:error).with(/attempt #{attempt.id} was not enqueued/)
      end
    end
  end
end
