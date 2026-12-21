class Option < ApplicationRecord
  belongs_to :question
  has_many :answers

  validates :body, presence: true
end
