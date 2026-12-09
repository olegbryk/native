# frozen_string_literal: true

class CreateMovieIdiomsAndUserIdioms < ActiveRecord::Migration[8.1]
  def change
    add_column :movies, :idiom_analysis_digest, :string

    create_table :movie_idioms do |t|
      t.references :movie, null: false, foreign_key: true
      t.references :idiom, null: false, foreign_key: true
      t.integer :frequency, null: false
      t.text :example_text, null: false
      t.string :example_time, null: false
      t.timestamps
    end
    add_index :movie_idioms, [ :movie_id, :idiom_id ], unique: true
    add_check_constraint :movie_idioms, "frequency > 0", name: "movie_idioms_positive_frequency"

    create_table :user_idioms do |t|
      t.references :user, null: false, foreign_key: true
      t.references :idiom, null: false, foreign_key: true
      t.string :status, null: false, default: "unseen"
      t.timestamps
    end
    add_index :user_idioms, [ :user_id, :idiom_id ], unique: true
    add_check_constraint :user_idioms, "status IN ('unseen', 'known', 'unknown', 'learning')", name: "user_idioms_valid_status"
  end
end
