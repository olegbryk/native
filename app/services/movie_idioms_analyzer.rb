# frozen_string_literal: true

require "digest"

class MovieIdiomsAnalyzer
  EXAMPLES_VERSION = "three-examples-v1"

  def initialize(movie)
    @movie = movie
  end

  def call
    digest = analysis_digest
    return load_movie_idioms if @movie.idiom_analysis_digest == digest

    persist_matches(MovieIdiomsFinder.new(@movie.subtitles).call, digest)
    load_movie_idioms
  end

  def current?
    @movie.idiom_analysis_digest == analysis_digest
  end

  private

  def analysis_digest
    dictionary_version = [ Idiom.count, Idiom.maximum(:updated_at), IdiomSense.maximum(:updated_at) ]
    Digest::SHA256.hexdigest([ EXAMPLES_VERSION, @movie.subtitles.to_s, dictionary_version.join(":") ].join("\0"))
  end

  def persist_matches(matches, digest)
    timestamp = Time.current
    rows = matches.map do |match|
      {
        movie_id: @movie.id,
        idiom_id: match.idiom.id,
        frequency: match.frequency,
        created_at: timestamp,
        updated_at: timestamp
      }
    end

    Movie.transaction do
      @movie.movie_idioms.delete_all
      MovieIdiom.insert_all!(rows) if rows.any?
      @movie.update_column(:idiom_analysis_digest, digest)
    end
  end

  def load_movie_idioms
    @movie.movie_idioms.includes(idiom: :idiom_senses).order(frequency: :desc, idiom_id: :asc).to_a
  end
end
