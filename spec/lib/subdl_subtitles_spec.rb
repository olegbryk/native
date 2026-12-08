# frozen_string_literal: true

require "rails_helper"

RSpec.describe SubdlSubtitles do
  describe "#fetch" do
    context "when English SRT files are available" do
      let(:srt) { "1\n00:00:01,000 --> 00:00:02,000\nHello!" }
      let(:search) do
        {
          "status" => true,
          "subtitles" => [
            ApiStubs.subtitle("wrong-format", "EN", "ass"),
            ApiStubs.subtitle("wrong-language", "FR", "srt"),
            { "n_id" => "selected", "unpack_files" => [ { "language" => "FR", "format" => "ass" },
              { "language" => "EN", "format" => "srt", "url" => "/subtitle/selected/file123" } ] }
          ]
        }
      end
      let(:service) { ApiStubs::SubdlClient.new(search: search, download: srt) }

      it "selects the first English SRT and downloads it by subtitle ID" do
        expect(service.fetch("tt1234567")).to eq(srt)
      end

      it "uses the IMDb ID and English language in its search" do
        service.fetch("tt1234567")

        expect(service.requests.first.query).to include("imdb_id=tt1234567", "languages=en")
      end

      it "downloads the selected subtitle file from SubDL" do
        service.fetch("tt1234567")

        expect(service.requests.last).to have_attributes(host: "dl.subdl.com", path: "/subtitle/selected/file123")
      end
    end

    context "when no English SRT exists" do
      let(:service) do
        ApiStubs::SubdlClient.new(search: { "status" => true, "subtitles" => [ ApiStubs.subtitle("other", "FR", "srt") ] })
      end

      it "returns nil without downloading" do
        expect([ service.fetch("tt1234567"), service.requests.size ]).to eq([ nil, 1 ])
      end
    end

    context "when the download is not an SRT file" do
      let(:service) do
        ApiStubs::SubdlClient.new(
          search: { "status" => true, "subtitles" => [ ApiStubs.subtitle("selected", "EN", "srt") ] },
          download: "WEBVTT\n\nHello"
        )
      end

      it "raises an API error" do
        expect { service.fetch("tt1234567") }.to raise_error(SubdlSubtitles::ApiError)
      end
    end
  end
end
