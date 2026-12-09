class User < ApplicationRecord
  class GoogleAuthenticationError < StandardError; end

  has_many :user_words, dependent: :destroy
  has_many :user_idioms, dependent: :destroy
  has_many :user_lemmas, dependent: :destroy
  has_many :user_movie_activities, dependent: :destroy
  has_many :lemmas, through: :user_lemmas
  has_many :idioms, through: :user_idioms
  has_many :movies, dependent: :restrict_with_exception
  has_many :youtube_videos, dependent: :restrict_with_exception

  validates :name, presence: true
  validates :email, uniqueness: { case_sensitive: false }, allow_nil: true
  validates :provider, uniqueness: { scope: :uid }, allow_nil: true

  def self.from_google_auth!(auth)
    raise GoogleAuthenticationError, "Google did not provide authentication details." unless auth.is_a?(Hash)

    provider = auth["provider"].to_s
    uid = auth["uid"].to_s
    info = auth["info"] || {}
    id_info = auth.dig("extra", "id_info") || {}
    email = info["email"].to_s.strip.downcase
    verified_email = [ true, "true" ].include?(id_info["email_verified"])

    unless provider == "google_oauth2" && uid.present? && email.present? && verified_email
      raise GoogleAuthenticationError, "Google did not verify the email address for this account."
    end

    transaction do
      user = find_by(provider: provider, uid: uid)
      unless user
        user = find_by(id: 1, provider: nil, uid: nil) || new
        user.assign_attributes(
          provider: provider,
          uid: uid,
          email: email,
          name: info["name"].presence || email.split("@").first
        )
        user.save!
      end
      user
    end
  rescue ActiveRecord::RecordNotUnique
    find_by!(provider: provider, uid: uid)
  end
end
