class PagesController < ApplicationController
  skip_before_action :authenticate_user!, only: %i[privacy_policy terms_of_service]

  def about
  end

  def privacy_policy
  end

  def terms_of_service
  end
end
