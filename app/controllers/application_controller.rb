class ApplicationController < ActionController::API
  include ErrorRendering

  # Rails would otherwise add a missing root key by itself, hiding a request that breaks the contract.
  wrap_parameters false

  private

  # Who is asking, as informed by the client. There is no authentication to prove it.
  def requester_id
    params.expect(:user_id)
  end

  # Unlike `require`, accepts an empty object: it is present but invalid, so it must get the list of problems.
  def object_param(name)
    value = params[name]
    raise ActionController::ParameterMissing.new(name) unless value.is_a?(ActionController::Parameters)

    value
  end
end
