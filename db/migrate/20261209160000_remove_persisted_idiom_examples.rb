# frozen_string_literal: true

class RemovePersistedIdiomExamples < ActiveRecord::Migration[8.1]
  def change
    remove_column :movie_idioms, :examples, :text, default: "[]", null: false
  end
end
