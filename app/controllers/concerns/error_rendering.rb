module ErrorRendering
  extend ActiveSupport::Concern

  included do
    rescue_from ActiveRecord::RecordNotFound do |error|
      render_error(status: :not_found, code: "not_found", message: "#{error.model || 'Record'} not found")
    end

    rescue_from ActionController::ParameterMissing do |error|
      render_error(status: :bad_request, code: "bad_request", message: "Missing or invalid parameter: #{error.param}")
    end

    rescue_from ActionDispatch::Http::Parameters::ParseError do
      render_error(status: :bad_request, code: "bad_request", message: "Request body is not valid JSON")
    end
  end

  private

  def render_error(status:, code:, message:, **extra)
    render json: { error: { code: code, message: message, **extra } }, status: status
  end

  # `details` is a list of `{ path:, message: }`.
  def render_validation_errors(message:, details:)
    render_error(status: :unprocessable_content, code: "validation_failed", message: message, details: details)
  end
end
