require "test_helper"

class SubtitleWordParserTest < ActiveSupport::TestCase
  test "counts spoken words while skipping SRT metadata and markup" do
    srt = "1\n00:00:47,197 --> 00:00:51,031\n<b>Dogville</b> was in Dogville.\n\n2\n00:00:51,447 --> 00:00:57,947\nIt’s a town &amp; it's quiet."

    assert_equal({ "dogville" => 2, "was" => 1, "in" => 1, "it's" => 2,
      "a" => 1, "town" => 1, "quiet" => 1 }, SubtitleWordParser.call(srt))
  end

  test "changing subtitles replaces movie frequencies without deleting shared words" do
    first = Movie.create!(imdb_id: "tt1234567", title: "First", year: "2022", imdb_rating: 8.2,
      subtitles: "1\n00:00:01,000 --> 00:00:02,000\nHello hello world")
    second = Movie.create!(imdb_id: "tt7654321", title: "Second", year: "2022", imdb_rating: 8.2,
      subtitles: "1\n00:00:01,000 --> 00:00:02,000\nHello again")

    assert_equal({ "hello" => 2, "world" => 1 }, first.movie_words.joins(:word).pluck("words.text", :frequency).to_h)
    first.update!(subtitles: "1\n00:00:01,000 --> 00:00:02,000\nGoodbye world")

    assert_equal({ "goodbye" => 1, "world" => 1 }, first.movie_words.joins(:word).pluck("words.text", :frequency).to_h)
    assert_equal 1, second.movie_words.joins(:word).where(words: { text: "hello" }).count
  end
end
