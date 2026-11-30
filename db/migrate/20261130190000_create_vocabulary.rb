class CreateVocabulary < ActiveRecord::Migration[8.1]
  def up
    create_table :users do |t|
      t.string :name, null: false
      t.timestamps
    end

    create_table :words do |t|
      t.string :text, null: false
      t.timestamps
    end
    add_index :words, :text, unique: true

    create_table :movie_words do |t|
      t.references :movie, null: false, foreign_key: true
      t.references :word, null: false, foreign_key: true
      t.integer :frequency, null: false
      t.timestamps
    end
    add_index :movie_words, [ :movie_id, :word_id ], unique: true
    add_check_constraint :movie_words, "frequency > 0", name: "movie_words_positive_frequency"

    create_table :user_words do |t|
      t.references :user, null: false, foreign_key: true
      t.references :word, null: false, foreign_key: true
      t.string :status, null: false, default: "unseen"
      t.timestamps
    end
    add_index :user_words, [ :user_id, :word_id ], unique: true
    add_check_constraint :user_words, "status IN ('unseen', 'known', 'unknown', 'learning')", name: "user_words_valid_status"

    User.create!(id: 1, name: "Олег")
    Movie.where.not(subtitles: [ nil, "" ]).find_each(&:sync_words!)
  end

  def down
    drop_table :user_words
    drop_table :movie_words
    drop_table :words
    drop_table :users
  end
end
