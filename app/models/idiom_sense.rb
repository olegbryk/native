# frozen_string_literal: true

class IdiomSense < ApplicationRecord
  belongs_to :idiom

  validates :source_sense_id, :definition, presence: true
  validates :source_sense_id, uniqueness: true
  validates :sense_number, numericality: { only_integer: true, greater_than: 0 }
end
