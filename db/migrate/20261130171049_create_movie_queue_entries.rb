class CreateMovieQueueEntries < ActiveRecord::Migration[8.1]
  def change
    create_table :movie_queue_entries do |t|
      t.references :movie, null: false, foreign_key: true
      t.bigint :priority, null: false
      t.integer :position, null: false

      t.timestamps
    end

    add_index :movie_queue_entries, [ :priority, :position ], unique: true
    add_index :movie_queue_entries, [ :priority, :movie_id ], unique: true
  end
end
