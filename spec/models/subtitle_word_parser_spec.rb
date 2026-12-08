# frozen_string_literal: true

require "rails_helper"

RSpec.describe SubtitleWordParser do
  let(:subtitles) { "1\n00:00:47,197 --> 00:00:51,031\n<b>Dogville</b> was in Dogville.\n\n2\n00:00:51,447 --> 00:00:57,947\nIt’s a town &amp; it's quiet." }
  let(:user) { User.create!(name: "Test") }
  let(:first) do
    Movie.create!(imdb_id: "tt1234567", title: "First", year: "2022", imdb_rating: 8.2,
      subtitles: "1\n00:00:01,000 --> 00:00:02,000\nHello hello world", user: user)
  end
  let(:second) do
    Movie.create!(imdb_id: "tt7654321", title: "Second", year: "2022", imdb_rating: 8.2,
      subtitles: "1\n00:00:01,000 --> 00:00:02,000\nHello again", user: user)
  end

  describe ".call" do
    before { second; first }

    it "counts spoken words while skipping SRT metadata and markup" do
      expect(described_class.call(subtitles)).to eq({ "dogville" => 2, "was" => 1, "in" => 1, "it's" => 2,
        "a" => 1, "town" => 1, "quiet" => 1 })
    end

    it "replaces movie frequencies without deleting words shared with another movie" do
      first.update!(subtitles: "1\n00:00:01,000 --> 00:00:02,000\nGoodbye world")

      expect(word_frequencies(first)).to eq({ "goodbye" => 1, "world" => 1 })
    end

    it "preserves words shared with another movie" do
      first.update!(subtitles: "1\n00:00:01,000 --> 00:00:02,000\nGoodbye world")

      expect(second.movie_words.joins(:word).where(words: { text: "hello" }).count).to eq(1)
    end
  end

  def word_frequencies(movie)
    movie.movie_words.joins(:word).pluck("words.text", :frequency).to_h
  end
end
