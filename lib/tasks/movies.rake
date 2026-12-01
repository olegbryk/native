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
end
