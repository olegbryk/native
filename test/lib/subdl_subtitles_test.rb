require "test_helper"

class SubdlSubtitlesTest < ActiveSupport::TestCase
  class StubbedSubdl < SubdlSubtitles
    attr_reader :requests

    def initialize(search:, download: nil)
      super(api_key: "test")
      @search = search
      @download = download
      @requests = []
    end

    private

    def get(uri, _redirects_left = 2)
      @requests << uri
      uri.path.end_with?("/search") ? @search.to_json : @download
    end
  end

  test "selects the first English SRT and downloads it by subtitle ID" do
    search = {
      "status" => true,
      "subtitles" => [
        subtitle("wrong-format", "EN", "ass"),
        subtitle("wrong-language", "FR", "srt"),
        { "n_id" => "selected", "unpack_files" => [ { "language" => "FR", "format" => "ass" },
          { "language" => "EN", "format" => "srt", "url" => "/subtitle/selected/file123" } ] }
      ]
    }
    srt = "1\n00:00:01,000 --> 00:00:02,000\nHello!"
    service = StubbedSubdl.new(search: search, download: srt)

    assert_equal srt, service.fetch("tt1234567")
    assert_includes service.requests.first.query, "imdb_id=tt1234567"
    assert_includes service.requests.first.query, "languages=en"
    assert_equal "dl.subdl.com", service.requests.last.host
    assert_equal "/subtitle/selected/file123", service.requests.last.path
  end

  test "returns nil without downloading when no English SRT exists" do
    service = StubbedSubdl.new(search: { "status" => true, "subtitles" => [ subtitle("other", "FR", "srt") ] })

    assert_nil service.fetch("tt1234567")
    assert_equal 1, service.requests.size
  end

  test "rejects a download that is not SRT" do
    service = StubbedSubdl.new(search: { "status" => true, "subtitles" => [ subtitle("selected", "EN", "srt") ] }, download: "WEBVTT\n\nHello")

    assert_raises(SubdlSubtitles::ApiError) { service.fetch("tt1234567") }
  end

  private

  def subtitle(id, language, format)
    { "n_id" => id, "unpack_files" => [ { "language" => language, "format" => format, "url" => "/subtitle/#{id}/file123" } ] }
  end
end
