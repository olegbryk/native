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

ActiveRecord::Schema[8.1].define(version: 2026_12_01_090000) do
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

  create_table "movie_words", force: :cascade do |t|
    t.integer "movie_id", null: false
    t.integer "word_id", null: false
    t.integer "frequency", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["movie_id", "word_id"], name: "index_movie_words_on_movie_id_and_word_id", unique: true
    t.index ["movie_id"], name: "index_movie_words_on_movie_id"
    t.index ["word_id"], name: "index_movie_words_on_word_id"
    t.check_constraint "frequency > 0", name: "movie_words_positive_frequency"
  end

  create_table "movies", force: :cascade do |t|
    t.string "imdb_id", null: false
    t.string "title", null: false
    t.string "year", null: false
    t.decimal "imdb_rating", precision: 3, scale: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "subtitles"
    t.boolean "is_new", default: false, null: false
    t.index ["imdb_id"], name: "index_movies_on_imdb_id", unique: true
  end

  create_table "user_words", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "word_id", null: false
    t.string "status", default: "unseen", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "word_id"], name: "index_user_words_on_user_id_and_word_id", unique: true
    t.index ["user_id"], name: "index_user_words_on_user_id"
    t.index ["word_id"], name: "index_user_words_on_word_id"
    t.check_constraint "status IN ('unseen', 'known', 'unknown', 'learning')", name: "user_words_valid_status"
  end

  create_table "users", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "words", force: :cascade do |t|
    t.string "text", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["text"], name: "index_words_on_text", unique: true
  end

  add_foreign_key "movie_queue_entries", "movies"
  add_foreign_key "movie_words", "movies"
  add_foreign_key "movie_words", "words"
  add_foreign_key "user_words", "users"
  add_foreign_key "user_words", "words"
end
