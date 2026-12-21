module Attempts
  # Always creates a new attempt: earlier ones, open or finished, are never reused.
  class Start
    def self.call(user:, quiz:)
      Attempt.create!(user: user, quiz: quiz, started_at: Time.current)
    end
  end
end
