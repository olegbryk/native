# frozen_string_literal: true

require "rails_helper"

RSpec.describe RandomMovies do
  subject(:service) { ApiStubs::RandomMoviesClient.new(movies) }

  let(:movies) do
    {
      1 => movie("Seven", "7.0"),
      2 => movie("Above", "7.1"),
      3 => movie("Other language", "8.0", language: "French"),
      4 => movie("Higher", "8.2")
    }
  end

  let(:result) { service.fetch(count: 2) }
  let(:under_threshold_service) { ApiStubs::RandomMoviesClient.new(1 => movie("Seven", "7.0")) }

  describe "#fetch" do
    it "returns only English movies with IMDb rating strictly greater than seven" do
      aggregate_failures do
        expect(result.map { |film| [ film[:title], film[:imdb_rating] ] }).to contain_exactly([ "Above", 7.1 ], [ "Higher", 8.2 ])
        expect(result).to all(satisfy { |film| film[:imdb_id].start_with?("tt") })
      end
    end

    it "reports when the API sample has too few qualifying movies" do
      expect { under_threshold_service.fetch(count: 1) }
        .to raise_error(RandomMovies::ApiError, /Found only 0/)
    end
  end

  def movie(title, rating, language: "English")
    { "Response" => "True", "Type" => "movie", "Language" => language,
      "Title" => title, "Year" => "2020", "imdbRating" => rating }
  end
end
