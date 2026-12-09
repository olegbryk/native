# frozen_string_literal: true

require "json"

class MovieIdiom < ApplicationRecord
  belongs_to :movie
  belongs_to :idiom

  validates :frequency, numericality: { only_integer: true, greater_than: 0 }
  validates :idiom_id, uniqueness: { scope: :movie_id }

  def example
    { time: example_time, text: example_text }
  end

  def examples
    JSON.parse(self[:examples]).presence || [ example ]
  rescue JSON::ParserError, TypeError
    [ example ]
  end
end
