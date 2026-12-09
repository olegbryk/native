require "json"

# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end
User.find_or_create_by!(id: 1) { |user| user.name = "Олег" }

idiom_data = JSON.parse(Rails.root.join("db/data/multiidiom_en.json").read)
timestamp = Time.current
idiom_data.each_slice(500) do |batch|
  Idiom.upsert_all(batch.map do |entry|
    { source_id: entry.fetch("source_id"), phrase: entry.fetch("phrase"), created_at: timestamp, updated_at: timestamp }
  end, unique_by: :index_idioms_on_source_id)
end

idiom_ids = Idiom.pluck(:source_id, :id).to_h
idiom_senses = idiom_data.flat_map do |entry|
  entry.fetch("senses").map do |sense|
    {
      idiom_id: idiom_ids.fetch(entry.fetch("source_id")),
      source_sense_id: sense.fetch("source_sense_id"),
      sense_number: sense.fetch("sense_number"),
      definition: sense.fetch("definition"),
      register: sense.fetch("register"),
      region: sense.fetch("region"),
      created_at: timestamp,
      updated_at: timestamp
    }
  end
end
idiom_senses.each_slice(500) do |batch|
  IdiomSense.upsert_all(batch, unique_by: :index_idiom_senses_on_source_sense_id)
end
