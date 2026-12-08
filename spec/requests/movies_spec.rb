# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Movies", type: :request do
  let(:user) { User.first || User.create!(name: "Test") }

  describe "GET /" do
    let(:queued_movie) { Movie.create!(movie("tt0000001", "Queued Film")) }

    it "renders the movie list without making API calls" do
      allow(RandomMovies).to receive(:fetch).and_raise("Unexpected movie API call")

      get root_path

      expect(response).to have_http_status(:success)
    end

    it "shows movies in the queue" do
      MovieQueueEntry.create!(movie: queued_movie, priority: 1, position: 0)

      get root_path

      expect(movie_link_texts).to include("Queued Film")
    end
  end

  describe "GET /movies/:id" do
    it "uses the local database" do
      Movie.create!(movie("tt1234567", "Example Film").merge(subtitles: "Saved subtitles"))

      get movie_path("tt1234567")

      aggregate_failures do
        expect(response).to have_http_status(:success)
        expect(document.css("h1").map(&:text)).to include("Example Film")
        expect(document.text).to include("IMDb 8.2")
        expect(document.text).to include("ID: tt1234567")
      end
    end

    it "keeps vocabulary and subtitles behind sign in" do
      Movie.create!(movie("tt1234567", "Example Film").merge(subtitles: "1\n00:00:01,000 --> 00:00:02,000\n<b>Hello</b>"))

      get movie_path("tt1234567")

      aggregate_failures do
        expect(document.text).to include("Sign in to explore vocabulary")
        expect(document.text).not_to include("<b>Hello</b>")
      end
    end

    it "returns 404 for an unknown movie" do
      get movie_path("tt9999999")

      expect(response).to have_http_status(:not_found)
    end
  end

  def document
    Nokogiri::HTML(response.body)
  end

  def movie_link_texts
    document.css("ol.movie-list a").map { |link| link.text.strip }
  end

  def movie(imdb_id, title)
    { imdb_id: imdb_id, title: title, year: "2022", imdb_rating: 8.2, user: user }
  end
end
