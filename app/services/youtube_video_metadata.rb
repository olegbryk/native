require "json"
require "cgi"
require "net/http"
require "uri"

class YoutubeVideoMetadata
  class Error < StandardError; end
  class InvalidUrl < Error; end
  class Unavailable < Error; end

  VIDEO_ID_FORMAT = YoutubeVideo::YOUTUBE_ID_FORMAT
  YOUTUBE_HOSTS = %w[youtube.com www.youtube.com m.youtube.com youtu.be].freeze

  def initialize(url)
    @submitted_url = url.to_s.strip
  end

  def fetch
    video_id = extract_video_id
    canonical_url = "https://www.youtube.com/watch?v=#{video_id}"
    response = request_oembed(canonical_url)

    {
      video_id: video_id,
      original_url: canonical_url,
      title: response.fetch("title"),
      thumbnail_url: response["thumbnail_url"],
      description: request_description(video_id)
    }
  rescue KeyError, JSON::ParserError, SocketError, Timeout::Error, SystemCallError, IOError, OpenSSL::SSL::SSLError => error
    raise Unavailable, "Couldn't fetch video information: #{error.message}"
  end

  private

  def extract_video_id
    uri = URI.parse(@submitted_url)
    host = uri.host&.downcase
    raise InvalidUrl unless %w[http https].include?(uri.scheme) && uri.userinfo.nil? && YOUTUBE_HOSTS.include?(host)

    video_id = if host == "youtu.be"
      uri.path.split("/").reject(&:blank?).first
    elsif uri.path == "/watch"
      uri.query && URI.decode_www_form(uri.query).to_h["v"]
    else
      uri.path.match(%r{\A/(?:shorts|embed|live)/([^/?]+)})&.[](1)
    end

    raise InvalidUrl unless video_id&.match?(VIDEO_ID_FORMAT)

    video_id
  rescue URI::InvalidURIError, ArgumentError
    raise InvalidUrl
  end

  def request_oembed(canonical_url)
    endpoint = URI("https://www.youtube.com/oembed")
    endpoint.query = URI.encode_www_form(url: canonical_url, format: "json")
    response = Net::HTTP.start(endpoint.host, endpoint.port, use_ssl: true, open_timeout: 3, read_timeout: 5) do |http|
      http.get(endpoint.request_uri)
    end

    raise Unavailable, "YouTube didn't return information for this video." unless response.is_a?(Net::HTTPSuccess)
    raise Unavailable, "YouTube response is too large." if response.body.bytesize > 1_000_000

    JSON.parse(response.body.dup.force_encoding(Encoding::UTF_8).scrub)
  end

  def request_description(video_id)
    uri = URI("https://www.youtube.com/watch?v=#{video_id}")
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 3, read_timeout: 8) do |http|
      http.get(uri.request_uri, { "User-Agent" => "Mozilla/5.0" })
    end
    return unless response.is_a?(Net::HTTPSuccess) && response.body.bytesize <= 5_000_000

    html = response.body.dup.force_encoding(Encoding::UTF_8).scrub
    player_description = extract_player_description(html)
    return player_description if player_description.present?

    extract_meta_description(html)
  rescue SocketError, Timeout::Error, SystemCallError, IOError, OpenSSL::SSL::SSLError => error
    Rails.logger.warn("Could not fetch YouTube description for #{video_id}: #{error.message}")
    nil
  end

  def extract_player_description(html)
    encoded_description = html.match(/"shortDescription"\s*:\s*("(?:\\.|[^"\\])*")/m)&.[](1)
    JSON.parse(encoded_description) if encoded_description
  rescue JSON::ParserError
    nil
  end

  def extract_meta_description(html)
    description_meta = html.scan(/<meta\b[^>]*>/i).find do |tag|
      tag.match?(/\bname=["']description["']/i)
    end
    content = description_meta&.match(/\bcontent=["']([^"']*)["']/i)&.[](1)
    CGI.unescapeHTML(content.to_s).encode(Encoding::UTF_8, invalid: :replace, undef: :replace).strip.presence
  end
end
