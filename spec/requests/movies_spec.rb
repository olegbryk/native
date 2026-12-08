# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Movies", type: :request do
  describe "GET /" do
    it "does not fetch movies from the APIs" do
      with_movie_results([]) do
        get root_path

        aggregate_failures do
          expect(response).to have_http_status(:success)
          expect(document.css("form[action='#{reroll_movies_path}']").size).to eq(1)
          expect(document.css("ol.movie-list li").size).to eq(0)
        end
      end
    end

    it "stores unique movies while recording each reroll" do
      with_movie_results([ first, second ]) do
        post reroll_movies_path
        post reroll_movies_path

        aggregate_failures do
          expect(response).to redirect_to(root_path)
          expect(MovieQueueEntry.maximum(:priority)).to eq(2)
          expect(Movie.count).to eq(3)
          expect(MovieQueueEntry.count).to eq(4)
          expect(Movie.find_by!(imdb_id: "tt0000002").title).to eq("Shared Again")
          expect(queue_movie_ids(priority: 2)).to eq(%w[tt0000002 tt0000003])
        end
      end
    end

    it "shows only the newest reroll" do
      with_movie_results([ first, second ]) do
        post reroll_movies_path
        post reroll_movies_path
        get root_path

        aggregate_failures do
          expect(response).to have_http_status(:success)
          expect(document.css("ol.movie-list li").size).to eq(2)
          expect(movie_link_texts).to eq([ "Shared Again", "Third" ])
        end
      end
    end

    let(:first) { [ movie("tt0000001", "First"), movie("tt0000002", "Shared") ] }
    let(:second) { [ movie("tt0000002", "Shared Again"), movie("tt0000003", "Third") ] }
  end

  describe "GET /movies/:id" do
    it "uses the local database" do
      Movie.create!(movie("tt1234567", "Example Film").merge(subtitles: "Saved subtitles"))

      with_subtitle_results([]) { get movie_path("tt1234567") }

      aggregate_failures do
        expect(response).to have_http_status(:success)
        expect(document.css("h1").map(&:text)).to include("Example Film")
        expect(document.text).to include("Рейтинг IMDb: 8.2")
        expect(document.text).to include("IMDb ID: tt1234567")
      end
    end

    it "renders saved subtitles as text" do
      Movie.create!(movie("tt1234567", "Example Film").merge(subtitles: "1\n00:00:01,000 --> 00:00:02,000\n<b>Hello</b>"))

      with_subtitle_results([]) { get movie_path("tt1234567") }

      aggregate_failures do
        expect(response).to have_http_status(:success)
        expect(document.css("pre.subtitles").first.text).to include("<b>Hello</b>")
        expect(document.css("pre.subtitles b")).to be_empty
      end
    end

    it "counts unique words by the first user's knowledge status" do
      movie = Movie.create!(movie("tt1234567", "Example Film").merge(subtitles: "1\n00:00:01,000 --> 00:00:02,000\nHello hello world and friends"))
      user = User.create!(id: 1, name: "Олег")
      UserWord.create!(user: user, word: Word.find_by!(text: "hello"), status: :known)
      UserWord.create!(user: user, word: Word.find_by!(text: "world"), status: :unknown)
      UserWord.create!(user: user, word: Word.find_by!(text: "friends"), status: :learning)

      with_subtitle_results([]) { get movie_path(movie.imdb_id) }

      section_text = document.at_css("section[aria-labelledby='vocabulary-heading']").text
      expect(section_text).to include("Унікальних слів: 4", "Знає: 1", "Не знає: 1", "Вчить: 1", "Невідомо: 1")
    end

    it "downloads subtitles once and saves them" do
      movie = Movie.create!(movie("tt1234567", "Example Film"))
      srt = "1\n00:00:01,000 --> 00:00:02,000\nHello!"

      with_subtitle_results([ srt ]) do
        2.times { get movie_path(movie.imdb_id) }
      end

      expect(movie.reload.subtitles).to eq(srt)
    end

    it "stays usable when no subtitles are available" do
      movie = Movie.create!(movie("tt1234567", "Example Film"))

      with_subtitle_results([ nil ]) { get movie_path(movie.imdb_id) }

      aggregate_failures do
        expect(response).to have_http_status(:success)
        expect(document.text).to include("Субтитри поки не знайдено.")
        expect(movie.reload.subtitles).to be_nil
      end
    end

    it "stays usable when the subtitle API fails" do
      movie = Movie.create!(movie("tt1234567", "Example Film"))

      with_subtitle_results([ SubdlSubtitles::ApiError.new("unavailable") ]) { get movie_path(movie.imdb_id) }

      aggregate_failures do
        expect(response).to have_http_status(:success)
        expect(document.text).to match(/Не вдалося завантажити субтитри/)
        expect(movie.reload.subtitles).to be_nil
      end
    end

    it "explains when the SubDL key is missing" do
      movie = Movie.create!(movie("tt1234567", "Example Film"))

      with_subtitle_results([ SubdlSubtitles::MissingApiKey.new("Set SUBDL_API_KEY") ]) { get movie_path(movie.imdb_id) }

      aggregate_failures do
        expect(response).to have_http_status(:success)
        expect(document.text).to match(/потрібен API-ключ SubDL/)
        expect(movie.reload.subtitles).to be_nil
      end
    end

    it "returns 404 for an unknown movie" do
      get movie_path("tt9999999")

      expect(response).to have_http_status(:not_found)
    end
  end

  it "keeps the previous queue when the movie API fails during reroll" do
    saved_movie = Movie.create!(movie("tt1234567", "Saved Film"))
    MovieQueueEntry.create!(movie: saved_movie, priority: 1, position: 0)

    with_movie_results([ RandomMovies::ApiError.new("unavailable") ]) { post reroll_movies_path }

    aggregate_failures do
      expect(response).to have_http_status(:service_unavailable)
      expect(document.css("h1").map(&:text)).to include("Не вдалося завантажити фільми")
      expect(MovieQueueEntry.count).to eq(1)
    end
  end

  def document
    Nokogiri::HTML(response.body)
  end

  def movie_link_texts
    document.css("ol.movie-list a").map { |link| link.text.strip }
  end

  def queue_movie_ids(priority:)
    MovieQueueEntry.where(priority: priority).order(:position).includes(:movie).map { |entry| entry.movie.imdb_id }
  end

  def movie(imdb_id, title)
    { imdb_id: imdb_id, title: title, year: "2022", imdb_rating: 8.2 }
  end
end
