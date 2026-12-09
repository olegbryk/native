# frozen_string_literal: true

class AddExamplesToMovieIdioms < ActiveRecord::Migration[8.1]
  def change
    add_column :movie_idioms, :examples, :text, default: "[]", null: false
  end
end
