Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check
  get "robots.txt", to: "sitemaps#robots", defaults: { format: :text }
  get "sitemap.xml", to: "sitemaps#index", defaults: { format: :xml }
  get "login", to: "sessions#new", as: :login
  delete "logout", to: "sessions#destroy", as: :logout
  get "profile/vocabulary/entries", to: "profiles#entries", as: :profile_vocabulary_entries
  resource :profile, only: :show, controller: "profiles" do
    patch "words/:word_id", action: :update_word, as: :word
    patch "lemmas/:lemma_id", action: :update_lemma, as: :lemma
    patch "idioms/:idiom_id", action: :update_idiom, as: :idiom
  end
  get "/auth/:provider/callback", to: "sessions#create"
  match "/auth/failure", to: "sessions#failure", via: %i[get post]

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  root "movies#index"
  get "about", to: "pages#about", as: :about
  get "privacy-policy", to: "pages#privacy_policy", as: :privacy_policy
  get "terms-of-service", to: "pages#terms_of_service", as: :terms_of_service
  resources :youtube_videos, only: %i[index show create] do
    post :fetch_subtitles, on: :member
  end
  resources :movies, only: %i[index show] do
    get :search, on: :collection
    post :import_search_result, on: :collection
    get :vocabulary, on: :member
    get :lemmas, on: :member
    get :idioms, on: :member
    post :analyze_lemmas, on: :member
    get "lemmas/:lemma_id/occurrences", to: "movie_lemmas#occurrences", as: :lemma_occurrences
    get "vocabulary/:word_id/occurrences", to: "movie_words#occurrences", as: :word_occurrences
    patch "vocabulary/:word_id", to: "movie_words#update", as: :vocabulary_word
    patch "lemmas/:lemma_id", to: "movie_lemmas#update", as: :lemma_status
    get "idioms/:idiom_id/examples", to: "movie_idioms#examples", as: :idiom_examples
    patch "idioms/:idiom_id", to: "movie_idioms#update", as: :idiom_status
  end
end
