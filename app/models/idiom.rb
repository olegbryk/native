# frozen_string_literal: true

class Idiom < ApplicationRecord
  has_many :idiom_senses, -> { order(:sense_number) }, dependent: :destroy
  has_many :movie_idioms, dependent: :destroy
  has_many :user_idioms, dependent: :destroy

  validates :source_id, :phrase, presence: true
  validates :source_id, uniqueness: true
end
