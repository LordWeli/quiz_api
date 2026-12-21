class Question < ApplicationRecord
  belongs_to :quiz
  has_many :options, -> { order(:id) }, dependent: :destroy
  has_many :answers

  validates :body, :explanation, :position, presence: true
end
