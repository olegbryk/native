class SessionsController < ApplicationController
  skip_before_action :authenticate_user!, only: %i[new create failure]

  def new
    if current_user
      redirect_to root_path
    elsif params[:return_to].present?
      session[:return_to] = internal_path_or_root(params[:return_to])
    end
  end

  def create
    user = User.from_google_auth!(request.env["omniauth.auth"])
    destination = session.delete(:return_to)
    reset_session
    session[:user_id] = user.id
    redirect_to internal_path_or_root(destination)
  rescue User::GoogleAuthenticationError, ActiveRecord::RecordInvalid => error
    redirect_to login_path, alert: error.message
  end

  def destroy
    reset_session
    redirect_to login_path
  end

  def failure
    Rails.logger.warn("Google sign-in failed: #{request.params['message']}")
    redirect_to login_path, alert: "Google sign-in failed. Please try again."
  end

  private

  def internal_path_or_root(path)
    return root_path unless path.to_s.match?(%r{\A/(?![/\\])})
    return root_path if path.start_with?("/auth/")

    path
  end
end
