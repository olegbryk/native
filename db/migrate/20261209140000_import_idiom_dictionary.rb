# frozen_string_literal: true

require "json"

class ImportIdiomDictionary < ActiveRecord::Migration[8.1]
  BATCH_SIZE = 500

  def up
    suppress_messages do
      idioms = JSON.parse(Rails.root.join("db/data/multiidiom_en.json").read)
      timestamp = Time.current

      import_idioms(idioms, timestamp)
      import_senses(idioms, timestamp)
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Idiom data may already be referenced by user progress."
  end

  private

  def import_idioms(idioms, timestamp)
    idioms.each_slice(BATCH_SIZE) do |batch|
      values = batch.map do |entry|
        [ entry.fetch("source_id"), entry.fetch("phrase"), timestamp, timestamp ]
          .map { |value| connection.quote(value) }
          .join(", ")
      end

      execute <<~SQL.squish
        INSERT INTO idioms (source_id, phrase, created_at, updated_at)
        VALUES #{values.map { |value| "(#{value})" }.join(", ")}
        ON CONFLICT(source_id) DO UPDATE SET
          phrase = excluded.phrase,
          updated_at = excluded.updated_at
      SQL
    end
  end

  def import_senses(idioms, timestamp)
    idiom_ids = connection.select_all("SELECT source_id, id FROM idioms").to_a
      .to_h { |row| [ row.fetch("source_id"), row.fetch("id") ] }

    senses = idioms.flat_map do |entry|
      entry.fetch("senses").map do |sense|
        [
          idiom_ids.fetch(entry.fetch("source_id")),
          sense.fetch("source_sense_id"),
          sense.fetch("sense_number"),
          sense.fetch("definition"),
          sense.fetch("register"),
          sense.fetch("region"),
          timestamp,
          timestamp
        ]
      end
    end

    senses.each_slice(BATCH_SIZE) do |batch|
      values = batch.map { |row| row.map { |value| connection.quote(value) }.join(", ") }

      execute <<~SQL.squish
        INSERT INTO idiom_senses
          (idiom_id, source_sense_id, sense_number, definition, register, region, created_at, updated_at)
        VALUES #{values.map { |value| "(#{value})" }.join(", ")}
        ON CONFLICT(source_sense_id) DO UPDATE SET
          idiom_id = excluded.idiom_id,
          sense_number = excluded.sense_number,
          definition = excluded.definition,
          register = excluded.register,
          region = excluded.region,
          updated_at = excluded.updated_at
      SQL
    end
  end
end
