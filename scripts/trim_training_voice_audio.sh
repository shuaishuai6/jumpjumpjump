#!/bin/sh
set -eu

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
audio_root="$script_dir/../assets/audio"
task_tmp_dir=$(mktemp -d /private/tmp/jumping-rhythm-voice-trim.XXXXXX)
file_index=0

find "$audio_root" -type f -name '*.mp3' -print0 |
  while IFS= read -r -d '' audio_file; do
    case "$audio_file" in
      "$audio_root/jump.mp3"|"$audio_root/jumping.mp3")
        continue
        ;;
      "$audio_root"/*)
        ;;
      *)
        echo "Unexpected audio path: $audio_file" >&2
        exit 1
        ;;
    esac

    file_index=$((file_index + 1))
    trimmed_file="$task_tmp_dir/voice-$file_index.mp3"
    ffmpeg -v error -i "$audio_file" \
      -af "silenceremove=start_periods=1:start_duration=0.02:start_threshold=-38dB:start_silence=0.04:stop_periods=-1:stop_duration=0.02:stop_threshold=-38dB:stop_silence=0.07" \
      -ar 24000 -ac 1 -b:a 96k "$trimmed_file"
    mv "$trimmed_file" "$audio_file"
  done

rmdir "$task_tmp_dir"
