class MovieQueueEntry < ApplicationRecord
  belongs_to :movie

  validates :priority, :position, presence: true
end
