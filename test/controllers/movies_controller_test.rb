require "test_helper"

class MoviesControllerTest < ActionDispatch::IntegrationTest
  test "home page lists ten movies with IMDb ratings and selection links" do
    movies = 10.times.map do |index|
      { title: "Movie #{index}", year: "2020", imdb_rating: 7.1, imdb_id: format("tt%07d", index) }
    end

    with_movie_result(:fetch, movies) { get root_path }

    assert_response :success
    assert_select "ol.movie-list li", 10
    assert_select "a[href=?]", movie_path(movies.first[:imdb_id]), text: "Movie 0"
    assert_select "ol.movie-list", text: /IMDb 7\.1/
  end

  test "selected movie page keeps the IMDb ID in its URL" do
    movie = { title: "Example Film", year: "2022", imdb_rating: 8.2, imdb_id: "tt1234567" }

    with_movie_result(:find, movie) { get movie_path(movie[:imdb_id]) }

    assert_response :success
    assert_select "h1", "Example Film"
    assert_select "p", text: "Рейтинг IMDb: 8.2"
    assert_select "p", text: "IMDb ID: tt1234567"
  end

  test "unknown movie returns 404" do
    with_movie_result(:find, nil) { get movie_path("tt9999999") }

    assert_response :not_found
  end

  test "API failure shows a retry page" do
    with_movie_result(:fetch, RandomMovies::ApiError.new("unavailable")) { get root_path }

    assert_response :service_unavailable
    assert_select "h1", "Не вдалося завантажити фільми"
  end

  private

  def with_movie_result(method, result)
    original = RandomMovies.method(method)
    RandomMovies.define_singleton_method(method) do |*|
      raise result if result.is_a?(Exception)

      result
    end
    yield
  ensure
    RandomMovies.define_singleton_method(method, original)
  end
end
