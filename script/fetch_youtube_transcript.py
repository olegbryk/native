import json
import sys

from youtube_transcript_api import YouTubeTranscriptApi


def main():
    video_id = sys.argv[1]
    transcript = YouTubeTranscriptApi().fetch(video_id, languages=["en"])
    print(json.dumps({
        "language": transcript.language_code,
        "generated": transcript.is_generated,
        "snippets": transcript.to_raw_data(),
    }, ensure_ascii=False))


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        print(json.dumps({
            "error": error.__class__.__name__,
            "message": str(error),
        }, ensure_ascii=False), file=sys.stderr)
        sys.exit(1)
