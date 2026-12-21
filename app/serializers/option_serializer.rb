# Used before an attempt is finished: must never include `correct`.
class OptionSerializer < ApplicationSerializer
  attributes :id, :body
end
