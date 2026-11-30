require "json"
require "net/http"
require "uri"

class SubdlSubtitles
  class ApiError < StandardError; end
  class MissingApiKey < ApiError; end

  BASE_URL = "https://api.subdl.com"
  SRT_TIMECODE = /\d{2}:\d{2}:\d{2},\d{3}\s*-->\s*\d{2}:\d{2}:\d{2},\d{3}/

  def self.fetch(imdb_id)
    new.fetch(imdb_id)
  end

  def initialize(api_key: ENV["SUBDL_API_KEY"])
    @api_key = api_key
  end

  def fetch(imdb_id)
    raise MissingApiKey, "Set SUBDL_API_KEY" if @api_key.to_s.empty?

    uri = URI("#{BASE_URL}/api/v2/subtitles/search")
    uri.query = URI.encode_www_form(imdb_id: imdb_id, languages: "en", type: "movie", unpack: 1)
    search = JSON.parse(get(uri))
    raise ApiError, "SubDL search failed" if search["status"] == false

    file = nil
    subtitle = Array(search["subtitles"]).find do |item|
      file = Array(item["unpack_files"]).find do |unpacked|
        unpacked["format"].to_s.downcase == "srt" && %w[en english].include?(unpacked["language"].to_s.downcase)
      end
    end
    return nil unless subtitle

    n_id = subtitle.fetch("n_id").to_s
    raise ApiError, "Invalid SubDL subtitle ID" unless n_id.match?(/\A[a-zA-Z0-9_-]+\z/)

    download_uri = URI.join("https://dl.subdl.com", file.fetch("url"))
    raise ApiError, "Unsafe SubDL file URL" unless download_uri.scheme == "https" && download_uri.host == "dl.subdl.com" && download_uri.path.start_with?("/subtitle/#{n_id}/")

    body = get(download_uri).dup.force_encoding(Encoding::UTF_8).scrub
    raise ApiError, "SubDL returned an invalid SRT file" if body.bytesize > 2_000_000 || !body.match?(SRT_TIMECODE)

    body
  rescue JSON::ParserError
    raise ApiError, "SubDL returned invalid JSON"
  rescue URI::InvalidURIError
    raise ApiError, "SubDL returned an invalid file URL"
  end

  private

  def get(uri, redirects_left = 2)
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
      http.get(uri.request_uri, "Authorization" => "Bearer #{@api_key}")
    end

    case response
    when Net::HTTPSuccess
      response.body
    when Net::HTTPRedirection
      location = URI.join(uri, response["location"].to_s)
      raise ApiError, "Unsafe SubDL redirect" unless redirects_left.positive? && location.scheme == "https" && location.host.to_s.end_with?(".subdl.com")

      get(location, redirects_left - 1)
    else
      raise ApiError, "SubDL returned HTTP #{response.code}"
    end
  rescue SocketError, SystemCallError, Timeout::Error => error
    raise ApiError, "Could not reach SubDL: #{error.class}"
  end
end
