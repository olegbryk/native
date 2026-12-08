FactoryBot.define do
  factory :movie do
    association :user
    sequence(:imdb_id) { |number| "tt#{number.to_s.rjust(7, '0')}" }
    title { "Example Film" }
    year { "2022" }
    imdb_rating { 8.2 }
  end
end
