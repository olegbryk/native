class EnqueueExistingMovieContentAnalysis < ActiveRecord::Migration[8.1]
  def up
    MovieContentAnalysisBackfillJob.perform_later
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Queued content analysis cannot be rolled back."
  end
end
