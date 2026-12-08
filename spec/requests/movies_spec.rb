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
    let(:subtitle_text) { "1\n00:00:01,000 --> 00:00:02,000\n<b>Hello</b>" }
    let(:movie_record) { Movie.create!(movie("tt1234567", "Example Film").merge(subtitles: subtitle_text)) }

    it "uses the local database" do
      get movie_path(movie_record.imdb_id)

      expect(document.text).to include("Example Film", "IMDb 8.2", "ID: tt1234567")
    end

    it "keeps vocabulary and subtitles behind sign in" do
      get movie_path(movie_record.imdb_id)

      expect([ document.text.include?("Sign in to explore vocabulary"), document.text.include?("<b>Hello</b>") ]).to eq([ true, false ])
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
