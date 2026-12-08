# frozen_string_literal: true

require "rails_helper"

RSpec.describe SubdlSubtitles do
  describe "#fetch" do
    it "selects the first English SRT and downloads it by subtitle ID" do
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

      aggregate_failures do
        expect(service.fetch("tt1234567")).to eq(srt)
        expect(service.requests.first.query).to include("imdb_id=tt1234567", "languages=en")
        expect(service.requests.last.host).to eq("dl.subdl.com")
        expect(service.requests.last.path).to eq("/subtitle/selected/file123")
      end
    end

    it "returns nil without downloading when no English SRT exists" do
      service = StubbedSubdl.new(search: { "status" => true, "subtitles" => [ subtitle("other", "FR", "srt") ] })

      aggregate_failures do
        expect(service.fetch("tt1234567")).to be_nil
        expect(service.requests.size).to eq(1)
      end
    end

    it "rejects a download that is not SRT" do
      service = StubbedSubdl.new(
        search: { "status" => true, "subtitles" => [ subtitle("selected", "EN", "srt") ] },
        download: "WEBVTT\n\nHello"
      )

      expect { service.fetch("tt1234567") }.to raise_error(SubdlSubtitles::ApiError)
    end
  end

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

  def subtitle(id, language, format)
    { "n_id" => id, "unpack_files" => [ { "language" => language, "format" => format, "url" => "/subtitle/#{id}/file123" } ] }
  end
end
