require "digest"

namespace :movie_lemmas do
  desc "Analyze or refresh lemmas for every movie that has subtitles"
  task analyze_all: :environment do
    movies = Movie.where("subtitles IS NOT NULL AND subtitles <> ''")
    total = movies.count
    failures = []

    puts "Analyzing lemmas for #{total} movies with subtitles..."

    movies.find_each.with_index(1) do |movie, index|
      result = MovieLemmaAnalyzer.new(movie).call
      puts "[#{index}/#{total}] #{movie.title}: #{result[:lemma_count]} lemmas, " \
           "#{result[:analyzed_occurrences]} occurrences, #{result[:skipped_occurrences]} skipped"
    rescue StandardError => error
      failures << [ movie, error ]
      warn "[#{index}/#{total}] #{movie.title} (#{movie.imdb_id}): #{error.class}: #{error.message}"
    end

    puts "Finished: #{total - failures.length}/#{total} movies analyzed successfully."
    next if failures.empty?

    raise "Lemma analysis failed for #{failures.length} movie(s): #{failures.map { |movie, _error| movie.imdb_id }.join(', ')}"
  end

  desc "Analyze lemmas only for movies with missing or outdated analysis"
  task analyze_missing: :environment do
    movies = Movie.where("subtitles IS NOT NULL AND subtitles <> ''").select do |movie|
      movie.lemma_analysis_digest != Digest::SHA256.hexdigest(movie.subtitles.to_s)
    end
    total = movies.length
    failures = []

    puts "Analyzing lemmas for #{total} unanalyzed or outdated movies..."

    movies.each_with_index do |movie, index|
      result = MovieLemmaAnalyzer.new(movie).call
      puts "[#{index + 1}/#{total}] #{movie.title}: #{result[:lemma_count]} lemmas, " \
           "#{result[:analyzed_occurrences]} occurrences, #{result[:skipped_occurrences]} skipped"
    rescue StandardError => error
      failures << [ movie, error ]
      warn "[#{index + 1}/#{total}] #{movie.title} (#{movie.imdb_id}): #{error.class}: #{error.message}"
    end

    puts "Finished: #{total - failures.length}/#{total} movies analyzed successfully."
    next if failures.empty?

    raise "Lemma analysis failed for #{failures.length} movie(s): #{failures.map { |movie, _error| movie.imdb_id }.join(', ')}"
  end
end
