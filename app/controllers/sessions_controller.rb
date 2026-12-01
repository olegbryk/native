class SessionsController < ApplicationController
  skip_before_action :authenticate_user!, only: %i[new create failure]

  def new
    redirect_to root_path if current_user
  end

  def create
    user = User.from_google_auth!(request.env["omniauth.auth"])
    destination = session.delete(:return_to)
    reset_session
    session[:user_id] = user.id
    redirect_to internal_path_or_root(destination), notice: "Вітаємо, #{user.name}!"
  rescue User::GoogleAuthenticationError, ActiveRecord::RecordInvalid => error
    redirect_to login_path, alert: error.message
  end

  def destroy
    reset_session
    redirect_to login_path, notice: "Ти вийшов з облікового запису."
  end

  def failure
    Rails.logger.warn("Google sign-in failed: #{request.params['message']}")
    redirect_to login_path, alert: "Не вдалося увійти через Google. Спробуй ще раз."
  end

  private

  def internal_path_or_root(path)
    return root_path unless path.to_s.match?(%r{\A/(?![/\\])})
    return root_path if path.start_with?("/auth/")

    path
  end
end
