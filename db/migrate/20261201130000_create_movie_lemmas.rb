class CreateMovieLemmas < ActiveRecord::Migration[8.1]
  def change
    create_table :lemmas do |t|
      t.string :text, null: false
      t.timestamps
    end
    add_index :lemmas, :text, unique: true

    create_table :word_lemmas do |t|
      t.references :word, null: false, foreign_key: true
      t.references :lemma, null: false, foreign_key: true
      t.string :part_of_speech, null: false
      t.timestamps
    end
    add_index :word_lemmas, [ :word_id, :lemma_id, :part_of_speech ], unique: true

    create_table :movie_lemma_words do |t|
      t.references :movie, null: false, foreign_key: true
      t.references :word, null: false, foreign_key: true
      t.references :lemma, null: false, foreign_key: true
      t.integer :frequency, null: false
      t.timestamps
    end
    add_index :movie_lemma_words, [ :movie_id, :word_id, :lemma_id ], unique: true, name: "index_movie_lemma_words_on_movie_word_lemma"
    add_index :movie_lemma_words, [ :movie_id, :lemma_id ]
    add_check_constraint :movie_lemma_words, "frequency > 0", name: "movie_lemma_words_positive_frequency"

    add_column :movies, :lemma_analysis_digest, :string
  end
end
