client_id = ENV["GOOGLE_CLIENT_ID"].presence
client_secret = ENV["GOOGLE_CLIENT_SECRET"].presence

if client_id && client_secret
  Rails.application.config.middleware.use OmniAuth::Builder do
    provider :google_oauth2, client_id, client_secret,
      scope: "email,profile",
      prompt: "select_account"
  end

  OmniAuth.config.request_validation_phase = OmniAuth::AuthenticityTokenProtection.new(key: :_csrf_token)
  OmniAuth.config.allowed_hosts = %w[
    localhost
    127.0.0.1
    nonterminally-thermotropic-janie.ngrok-free.dev
    babf-45-89-89-208.ngrok-free.app
    photoelastic-extollingly-lorelai.ngrok-free.dev
  ]
end
