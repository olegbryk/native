# frozen_string_literal: true

class CreateIdioms < ActiveRecord::Migration[8.1]
  def change
    create_table :idioms do |t|
      t.string :source_id, null: false
      t.string :phrase, null: false
      t.timestamps
    end
    add_index :idioms, :source_id, unique: true
    add_index :idioms, :phrase

    create_table :idiom_senses do |t|
      t.references :idiom, null: false, foreign_key: true
      t.string :source_sense_id, null: false
      t.integer :sense_number, null: false
      t.text :definition, null: false
      t.string :register, null: false, default: ""
      t.string :region, null: false, default: ""
      t.timestamps
    end
    add_index :idiom_senses, :source_sense_id, unique: true
    add_index :idiom_senses, [ :idiom_id, :sense_number ]
  end
end
