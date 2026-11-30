# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_11_30_180523) do
  create_table "movie_queue_entries", force: :cascade do |t|
    t.integer "movie_id", null: false
    t.bigint "priority", null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["movie_id"], name: "index_movie_queue_entries_on_movie_id"
    t.index ["priority", "movie_id"], name: "index_movie_queue_entries_on_priority_and_movie_id", unique: true
    t.index ["priority", "position"], name: "index_movie_queue_entries_on_priority_and_position", unique: true
  end

  create_table "movies", force: :cascade do |t|
    t.string "imdb_id", null: false
    t.string "title", null: false
    t.string "year", null: false
    t.decimal "imdb_rating", precision: 3, scale: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "subtitles"
    t.index ["imdb_id"], name: "index_movies_on_imdb_id", unique: true
  end

  add_foreign_key "movie_queue_entries", "movies"
end
