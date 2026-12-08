# frozen_string_literal: true

require "rails_helper"

RSpec.describe SubtitleWordParser do
  let(:subtitles) { "1\n00:00:47,197 --> 00:00:51,031\n<b>Dogville</b> was in Dogville.\n\n2\n00:00:51,447 --> 00:00:57,947\nIt’s a town &amp; it's quiet." }
  let(:user) { create(:user) }
  let(:first) do
    create(:movie, imdb_id: "tt1234567", title: "First", user: user,
      subtitles: "1\n00:00:01,000 --> 00:00:02,000\nHello hello world")
  end
  let(:second) do
    create(:movie, imdb_id: "tt7654321", title: "Second", user: user,
      subtitles: "1\n00:00:01,000 --> 00:00:02,000\nHello again")
  end

  describe ".call" do
    before { second; first }

    it "counts spoken words while skipping SRT metadata and markup" do
      expect(described_class.call(subtitles)).to eq({ "dogville" => 2, "was" => 1, "in" => 1, "it's" => 2,
        "a" => 1, "town" => 1, "quiet" => 1 })
    end

    it "replaces movie frequencies without deleting words shared with another movie" do
      first.update!(subtitles: "1\n00:00:01,000 --> 00:00:02,000\nGoodbye world")

      expect(first.movie_words.joins(:word).pluck("words.text", :frequency).to_h)
        .to eq({ "goodbye" => 1, "world" => 1 })
    end

    it "preserves words shared with another movie" do
      first.update!(subtitles: "1\n00:00:01,000 --> 00:00:02,000\nGoodbye world")

      expect(second.movie_words.joins(:word).where(words: { text: "hello" }).count).to eq(1)
    end
  end
end
