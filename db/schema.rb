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

ActiveRecord::Schema[8.1].define(version: 2026_12_09_150000) do
  create_table "idiom_senses", force: :cascade do |t|
    t.integer "idiom_id", null: false
    t.string "source_sense_id", null: false
    t.integer "sense_number", null: false
    t.text "definition", null: false
    t.string "register", default: "", null: false
    t.string "region", default: "", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["idiom_id", "sense_number"], name: "index_idiom_senses_on_idiom_id_and_sense_number"
    t.index ["idiom_id"], name: "index_idiom_senses_on_idiom_id"
    t.index ["source_sense_id"], name: "index_idiom_senses_on_source_sense_id", unique: true
  end

  create_table "idioms", force: :cascade do |t|
    t.string "source_id", null: false
    t.string "phrase", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["phrase"], name: "index_idioms_on_phrase"
    t.index ["source_id"], name: "index_idioms_on_source_id", unique: true
  end

  create_table "lemmas", force: :cascade do |t|
    t.string "text", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["text"], name: "index_lemmas_on_text", unique: true
  end

  create_table "movie_idioms", force: :cascade do |t|
    t.integer "movie_id", null: false
    t.integer "idiom_id", null: false
    t.integer "frequency", null: false
    t.text "example_text", null: false
    t.string "example_time", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "examples", default: "[]", null: false
    t.index ["idiom_id"], name: "index_movie_idioms_on_idiom_id"
    t.index ["movie_id", "idiom_id"], name: "index_movie_idioms_on_movie_id_and_idiom_id", unique: true
    t.index ["movie_id"], name: "index_movie_idioms_on_movie_id"
    t.check_constraint "frequency > 0", name: "movie_idioms_positive_frequency"
  end

  create_table "movie_lemma_words", force: :cascade do |t|
    t.integer "movie_id", null: false
    t.integer "word_id", null: false
    t.integer "lemma_id", null: false
    t.integer "frequency", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lemma_id"], name: "index_movie_lemma_words_on_lemma_id"
    t.index ["movie_id", "lemma_id"], name: "index_movie_lemma_words_on_movie_id_and_lemma_id"
    t.index ["movie_id", "word_id", "lemma_id"], name: "index_movie_lemma_words_on_movie_word_lemma", unique: true
    t.index ["movie_id"], name: "index_movie_lemma_words_on_movie_id"
    t.index ["word_id"], name: "index_movie_lemma_words_on_word_id"
    t.check_constraint "frequency > 0", name: "movie_lemma_words_positive_frequency"
  end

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
    t.string "lemma_analysis_digest"
    t.text "description"
    t.integer "youtube_video_id"
    t.integer "user_id", null: false
    t.string "poster_path"
    t.string "idiom_analysis_digest"
    t.index ["imdb_id"], name: "index_movies_on_imdb_id", unique: true
    t.index ["user_id"], name: "index_movies_on_user_id"
    t.index ["youtube_video_id"], name: "index_movies_on_youtube_video_id", unique: true
  end

  create_table "user_idioms", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "idiom_id", null: false
    t.string "status", default: "unseen", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["idiom_id"], name: "index_user_idioms_on_idiom_id"
    t.index ["user_id", "idiom_id"], name: "index_user_idioms_on_user_id_and_idiom_id", unique: true
    t.index ["user_id"], name: "index_user_idioms_on_user_id"
    t.check_constraint "status IN ('unseen', 'known', 'unknown', 'learning')", name: "user_idioms_valid_status"
  end

  create_table "user_lemmas", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "lemma_id", null: false
    t.string "status", default: "unseen", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lemma_id"], name: "index_user_lemmas_on_lemma_id"
    t.index ["user_id", "lemma_id"], name: "index_user_lemmas_on_user_id_and_lemma_id", unique: true
    t.index ["user_id"], name: "index_user_lemmas_on_user_id"
    t.check_constraint "status IN ('unseen', 'known', 'unknown', 'learning')", name: "user_lemmas_valid_status"
  end

  create_table "user_movie_activities", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "movie_id", null: false
    t.datetime "last_studied_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["movie_id"], name: "index_user_movie_activities_on_movie_id"
    t.index ["user_id", "movie_id"], name: "index_user_movie_activities_on_user_id_and_movie_id", unique: true
    t.index ["user_id"], name: "index_user_movie_activities_on_user_id"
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
    t.string "provider"
    t.string "uid"
    t.string "email"
    t.index ["email"], name: "index_users_on_email", unique: true, where: "email IS NOT NULL"
    t.index ["provider", "uid"], name: "index_users_on_provider_and_uid", unique: true
  end

  create_table "word_lemmas", force: :cascade do |t|
    t.integer "word_id", null: false
    t.integer "lemma_id", null: false
    t.string "part_of_speech", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lemma_id"], name: "index_word_lemmas_on_lemma_id"
    t.index ["word_id", "lemma_id", "part_of_speech"], name: "index_word_lemmas_on_word_id_and_lemma_id_and_part_of_speech", unique: true
    t.index ["word_id"], name: "index_word_lemmas_on_word_id"
  end

  create_table "words", force: :cascade do |t|
    t.string "text", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["text"], name: "index_words_on_text", unique: true
  end

  create_table "youtube_videos", force: :cascade do |t|
    t.string "video_id", null: false
    t.string "title", null: false
    t.string "original_url", null: false
    t.string "thumbnail_url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "description"
    t.integer "user_id", null: false
    t.index ["user_id"], name: "index_youtube_videos_on_user_id"
    t.index ["video_id"], name: "index_youtube_videos_on_video_id", unique: true
  end

  add_foreign_key "idiom_senses", "idioms"
  add_foreign_key "movie_idioms", "idioms"
  add_foreign_key "movie_idioms", "movies"
  add_foreign_key "movie_lemma_words", "lemmas"
  add_foreign_key "movie_lemma_words", "movies"
  add_foreign_key "movie_lemma_words", "words"
  add_foreign_key "movie_queue_entries", "movies"
  add_foreign_key "movie_words", "movies"
  add_foreign_key "movie_words", "words"
  add_foreign_key "movies", "users"
  add_foreign_key "movies", "youtube_videos"
  add_foreign_key "user_idioms", "idioms"
  add_foreign_key "user_idioms", "users"
  add_foreign_key "user_lemmas", "lemmas"
  add_foreign_key "user_lemmas", "users"
  add_foreign_key "user_movie_activities", "movies"
  add_foreign_key "user_movie_activities", "users"
  add_foreign_key "user_words", "users"
  add_foreign_key "user_words", "words"
  add_foreign_key "word_lemmas", "lemmas"
  add_foreign_key "word_lemmas", "words"
  add_foreign_key "youtube_videos", "users"
end
