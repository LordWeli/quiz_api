class Quiz < ApplicationRecord
  # Declared before questions: a quiz with attempts must be refused before its questions are destroyed.
  has_many :attempts, dependent: :restrict_with_error
  has_many :questions, -> { order(:position) }, dependent: :destroy

  validates :title, presence: true
end
