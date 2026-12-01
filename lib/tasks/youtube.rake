namespace :youtube do
  desc "Fetch and save descriptions for YouTube videos that do not have one"
  task refresh_descriptions: :environment do
    YoutubeVideo.where(description: [ nil, "" ]).find_each do |video|
      description = YoutubeVideoMetadata.new(video.original_url).fetch[:description]
      next if description.blank?

      video.update!(description: description)
      puts "Updated description: #{video.title}"
    rescue YoutubeVideoMetadata::Error, ActiveRecord::RecordInvalid => error
      warn "Could not update description for #{video.video_id}: #{error.message}"
    end
  end
end
