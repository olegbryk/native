require "test_helper"

class MoviesControllerTest < ActionDispatch::IntegrationTest
  test "opening the page does not fetch movies from the APIs" do
    with_movie_results([]) do
      get root_path
      assert_response :success
      assert_select "form[action=?]", reroll_movies_path
      assert_select "ol.movie-list li", 0
    end
  end

  test "reroll stores unique movies and shows only the newest queue" do
    first = [ movie("tt0000001", "First"), movie("tt0000002", "Shared") ]
    second = [ movie("tt0000002", "Shared Again"), movie("tt0000003", "Third") ]

    with_movie_results([ first, second ]) do
      post reroll_movies_path
      assert_redirected_to root_path
      assert_equal 1, MovieQueueEntry.maximum(:priority)

      get root_path
      assert_select "ol.movie-list li", 2
      assert_select "a[href=?]", movie_path("tt0000001"), text: "First"

      post reroll_movies_path
      assert_redirected_to root_path
      assert_equal 2, MovieQueueEntry.maximum(:priority)
      assert_equal 3, Movie.count
      assert_equal 4, MovieQueueEntry.count
      assert_equal "Shared Again", Movie.find_by!(imdb_id: "tt0000002").title
      assert_equal [ "tt0000002", "tt0000003" ], MovieQueueEntry.where(priority: 2).order(:position).includes(:movie).map { |entry| entry.movie.imdb_id }

      2.times do
        get root_path
        assert_response :success
        assert_select "ol.movie-list li", 2
        assert_select "a[href=?]", movie_path("tt0000001"), count: 0
        assert_select "a[href=?]", movie_path("tt0000002"), text: "Shared Again"
        assert_select "a[href=?]", movie_path("tt0000003"), text: "Third"
      end
    end
  end

  test "selected movie page uses the local database" do
    Movie.create!(movie("tt1234567", "Example Film"))

    with_movie_results([]) { get movie_path("tt1234567") }

    assert_response :success
    assert_select "h1", "Example Film"
    assert_select "p", text: "Рейтинг IMDb: 8.2"
    assert_select "p", text: "IMDb ID: tt1234567"
  end

  test "unknown movie returns 404" do
    get movie_path("tt9999999")

    assert_response :not_found
  end

  test "API failure during reroll keeps the previous queue" do
    saved_movie = Movie.create!(movie("tt1234567", "Saved Film"))
    MovieQueueEntry.create!(movie: saved_movie, priority: 1, position: 0)

    with_movie_results([ RandomMovies::ApiError.new("unavailable") ]) { post reroll_movies_path }

    assert_response :service_unavailable
    assert_select "h1", "Не вдалося завантажити фільми"
    assert_equal 1, MovieQueueEntry.count
  end

  private

  def movie(imdb_id, title)
    { imdb_id: imdb_id, title: title, year: "2022", imdb_rating: 8.2 }
  end

  def with_movie_results(results)
    original = RandomMovies.method(:fetch)
    RandomMovies.define_singleton_method(:fetch) do |*|
      result = results.shift || raise("Unexpected API call")
      raise result if result.is_a?(Exception)

      result
    end
    yield
  ensure
    RandomMovies.define_singleton_method(:fetch, original)
  end
end
