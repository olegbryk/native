class User < ApplicationRecord
  has_many :user_words, dependent: :destroy
  has_many :user_lemmas, dependent: :destroy
  has_many :lemmas, through: :user_lemmas

  validates :name, presence: true
end
