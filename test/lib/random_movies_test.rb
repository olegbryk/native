require "test_helper"

class RandomMoviesTest < ActiveSupport::TestCase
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

  test "returns only English movies with IMDb rating strictly greater than seven" do
    movies = {
      1 => movie("Seven", "7.0"),
      2 => movie("Above", "7.1"),
      3 => movie("Other language", "8.0", language: "French"),
      4 => movie("Higher", "8.2")
    }

    result = StubbedMovies.new(movies).fetch(count: 2)

    assert_equal %w[Above Higher], result.map { |film| film[:title] }.sort
    assert_equal [ 7.1, 8.2 ], result.map { |film| film[:imdb_rating] }.sort
    assert result.all? { |film| film[:imdb_id].start_with?("tt") }
  end

  test "reports when the API sample has too few qualifying movies" do
    error = assert_raises(RandomMovies::ApiError) do
      StubbedMovies.new(1 => movie("Seven", "7.0")).fetch(count: 1)
    end

    assert_match(/Found only 0/, error.message)
  end

  test "finds a selected movie by IMDb ID" do
    service = StubbedMovies.new(2 => movie("Selected", "8.2"))

    assert_equal "Selected", service.find("tt0000002")[:title]
    assert_nil service.find("invalid-id")
  end

  private

  def movie(title, rating, language: "English")
    { "Response" => "True", "Type" => "movie", "Language" => language,
      "Title" => title, "Year" => "2020", "imdbRating" => rating }
  end
end
