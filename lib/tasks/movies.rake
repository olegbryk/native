require "set"

namespace :movies do
  desc "Fill the next movie queue batch with random English-language movies that have subtitles"
  task load_random: :environment do
    result = RandomMovieQueueLoader.new.call

    if result.added_count.positive?
      puts "Added #{result.added_count} movie(s) to the queue."
    else
      puts "No new movies found."
    end

    puts "Stopped early: #{result.error}" if result.error.present?
  end

  desc "Fetch English short descriptions for existing movies from TMDB"
  task fetch_descriptions: :environment do
    movies = Movie.where(description: [ nil, "" ]).order(:id)
    total = movies.count
    fetcher = MovieTitleSearch.new
    updated = 0
    missing = 0

    puts "Fetching descriptions for #{total} movie(s)..."
    movies.find_each do |movie|
      description = fetcher.description_for_imdb(movie.imdb_id)
      if description.present?
        movie.update_column(:description, description)
        updated += 1
        puts "Updated #{movie.imdb_id}: #{movie.title}"
      else
        missing += 1
        puts "No English description found for #{movie.imdb_id}: #{movie.title}"
      end
    rescue MovieTitleSearch::ApiError => error
      warn "Stopped at #{movie.imdb_id} (#{movie.title}): #{error.message}"
      raise
    end

    puts "Done. Updated #{updated}; no description found for #{missing}."
  end
end
