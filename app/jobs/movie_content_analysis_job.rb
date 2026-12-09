# frozen_string_literal: true

require "digest"

class MovieContentAnalysisJob < ApplicationJob
  queue_as :background

  def self.needs_analysis?(movie)
    return false if movie.subtitles.blank?

    lemma_digest = Digest::SHA256.hexdigest(movie.subtitles.to_s)
    movie.lemma_analysis_digest != lemma_digest || !MovieIdiomsAnalyzer.new(movie).current?
  end

  def perform(movie_id)
    movie = Movie.find_by(id: movie_id)
    return unless movie&.subtitles.present?

    current_digest = Digest::SHA256.hexdigest(movie.subtitles.to_s)
    MovieLemmaAnalyzer.new(movie).call unless movie.lemma_analysis_digest == current_digest
    MovieIdiomsAnalyzer.new(movie).call
  end
end
