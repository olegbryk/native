# frozen_string_literal: true

class RemoveMovieIdiomExampleColumns < ActiveRecord::Migration[8.1]
  def change
    remove_column :movie_idioms, :example_text, :text
    remove_column :movie_idioms, :example_time, :string
  end
end
