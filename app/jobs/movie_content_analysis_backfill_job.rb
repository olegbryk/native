# frozen_string_literal: true

class MovieContentAnalysisBackfillJob < ApplicationJob
  queue_as :background

  def perform
    queued_count = 0

    Movie.find_each do |movie|
      next unless MovieContentAnalysisJob.needs_analysis?(movie)

      MovieContentAnalysisJob.perform_later(movie.id)
      queued_count += 1
    end

    Rails.logger.info("[MovieContentAnalysisBackfillJob] queued=#{queued_count}")
  end
end
