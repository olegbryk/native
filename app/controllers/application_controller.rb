class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  before_action :authenticate_user!

  helper_method :current_user, :google_oauth_configured?, :safe_return_path

  def current_user
    @current_user ||= User.find_by(id: session[:user_id])
  end

  def google_oauth_configured?
    ENV["GOOGLE_CLIENT_ID"].present? && ENV["GOOGLE_CLIENT_SECRET"].present?
  end

  def safe_return_path(fallback)
    candidate = params[:return_to].to_s
    return fallback unless candidate.start_with?("/") && !candidate.start_with?("//") && !candidate.include?("\\")

    candidate
  end

  private

  def authenticate_user!
    return if current_user

    session[:return_to] = request.fullpath if request.get? && request.path != login_path && !request.path.start_with?("/auth/")
    redirect_to login_path
  end
end
