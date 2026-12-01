class CreateUserLemmas < ActiveRecord::Migration[8.1]
  def up
    create_table :user_lemmas do |t|
      t.references :user, null: false, foreign_key: true
      t.references :lemma, null: false, foreign_key: true
      t.string :status, null: false, default: "unseen"
      t.timestamps
    end
    add_index :user_lemmas, [ :user_id, :lemma_id ], unique: true
    add_check_constraint :user_lemmas, "status IN ('unseen', 'known', 'unknown', 'learning')", name: "user_lemmas_valid_status"

    backfill_user_lemmas
  end

  def down
    drop_table :user_lemmas
  end

  private

  def backfill_user_lemmas
    rows = connection.select_all(<<~SQL)
      SELECT user_words.user_id, word_lemmas.lemma_id, user_words.status, user_words.updated_at, user_words.id
      FROM user_words
      INNER JOIN word_lemmas ON word_lemmas.word_id = user_words.word_id
      ORDER BY user_words.updated_at ASC, user_words.id ASC
    SQL

    latest_statuses = rows.to_a.group_by { |row| [ row["user_id"], row["lemma_id"] ] }.values.map(&:last)
    timestamp = connection.quote(Time.current)
    latest_statuses.each do |row|
      connection.execute(<<~SQL)
        INSERT INTO user_lemmas (user_id, lemma_id, status, created_at, updated_at)
        VALUES (
          #{connection.quote(row["user_id"])},
          #{connection.quote(row["lemma_id"])},
          #{connection.quote(row["status"])},
          #{timestamp},
          #{timestamp}
        )
      SQL
    end
  end
end
