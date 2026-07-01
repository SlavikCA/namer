#!/bin/bash

ABEKA_DIR="/home/david/Abeka5"

find "$ABEKA_DIR" -type f -name '*.mp4' | while read -r VIDEO_FILE; do
  DIR=$(dirname "$VIDEO_FILE")
  BASENAME=$(basename "$VIDEO_FILE")

  # Match single-digit numeric files only, e.g. "1.mp4" → "01.mp4"
  if [[ "$BASENAME" =~ ^([0-9])\.mp4$ ]]; then
    NEW_NAME="0${BASH_REMATCH[1]}.mp4"
    NEW_FILE="$DIR/$NEW_NAME"
    mv "$VIDEO_FILE" "$NEW_FILE"
    echo "Padded: $BASENAME → $NEW_NAME"
  fi
done

echo "Done."