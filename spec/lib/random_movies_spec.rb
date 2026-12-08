# frozen_string_literal: true

require "rails_helper"

RSpec.describe RandomMovies do
  let(:movies) do
    {
      1 => movie("Seven", "7.0"),
      2 => movie("Above", "7.1"),
      3 => movie("Other language", "8.0", language: "French"),
      4 => movie("Higher", "8.2")
    }
  end

  subject(:service) { StubbedMovies.new(movies) }

  describe "#fetch" do
    it "returns only English movies with IMDb rating strictly greater than seven" do
      result = service.fetch(count: 2)

      aggregate_failures do
        expect(result.map { |film| film[:title] }.sort).to eq(%w[Above Higher])
        expect(result.map { |film| film[:imdb_rating] }.sort).to eq([ 7.1, 8.2 ])
        expect(result).to all(satisfy { |film| film[:imdb_id].start_with?("tt") })
      end
    end

    it "reports when the API sample has too few qualifying movies" do
      service = StubbedMovies.new(1 => movie("Seven", "7.0"))

      expect { service.fetch(count: 1) }
        .to raise_error(RandomMovies::ApiError, /Found only 0/)
    end
  end

  class StubbedMovies < RandomMovies
    def initialize(movies)
      super(tmdb_token: "test", omdb_key: "test", random: Random.new(1))
      @movies = movies
    end

    private

    def get_json(uri, _headers = {})
      params = URI.decode_www_form(uri.query.to_s).to_h
      case uri.path
      when "/3/discover/movie"
        { "total_pages" => 1, "results" => @movies.keys.map { |id| { "id" => id, "original_language" => "en" } } }
      when %r{\A/3/movie/(\d+)/external_ids\z}
        { "imdb_id" => "tt#{Regexp.last_match(1)}" }
      when "/"
        @movies.fetch(params.fetch("i").delete_prefix("tt").to_i)
      end
    end
  end

  def movie(title, rating, language: "English")
    { "Response" => "True", "Type" => "movie", "Language" => language,
      "Title" => title, "Year" => "2020", "imdbRating" => rating }
  end
end
