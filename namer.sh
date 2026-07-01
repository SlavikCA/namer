#!/bin/bash

ABEKA_DIR="/home/david/Abeka5"
API_URL="https://gemma4.acloud.app/v1/chat/completions"
API_KEY="fursov"

# Process all .mp4 files recursively
find "$ABEKA_DIR" -type f -name '*.mp4' | sort | while read -r VIDEO_FILE; do
  DIR=$(dirname "$VIDEO_FILE")
  BASENAME=$(basename "$VIDEO_FILE" .mp4)
  # Extract only leading digits (ignore any existing name text)
  BASENAME=$(echo "$BASENAME" | grep -oP '^\d+')

  echo "Processing: $VIDEO_FILE"

  # 1. Extract first frame of the video
  FRAME_FILE="/tmp/namer_frame.png"
  ffmpeg -y -loglevel error -i "$VIDEO_FILE" -vframes 1 -q:v 2 "$FRAME_FILE"

  if [ ! -f "$FRAME_FILE" ]; then
    echo "  ERROR: Failed to extract frame from $VIDEO_FILE"
    continue
  fi

  # 2. Base64-encode the frame
  base64 -w 0 "$FRAME_FILE" | tr -d '\n' > /tmp/namer_image_b64.txt

  # 3. Build JSON payload and send request with retries
  jq -n \
    --rawfile image /tmp/namer_image_b64.txt \
    '{
      model: "local-vla-gemma4B",
      chat_template_kwargs: {enable_thinking: false},
      messages: [{
        role: "user",
        content: [
          {type: "text", text: "What is the lesson name? Reply only with the name, e.g. Bible or History"},
          {type: "image_url", image_url: {url: ("data:image/png;base64," + $image)}}
        ]
      }]
    }' > /tmp/namer_request.json

  RESPONSE=""
  for i in $(seq 1 10); do
    echo "  Attempt $i/10..."
    RESPONSE=$(curl -s "$API_URL" \
      -H "x-api-key: $API_KEY" \
      -H "Content-Type: application/json" \
      --data-binary @/tmp/namer_request.json |
      jq -r '.choices[0].message.content')

    if [ -n "$RESPONSE" ] && [ "$RESPONSE" != "null" ]; then
      break
    fi

    if [ "$i" -lt 10 ]; then
      echo "  Failed, retrying in 6s..."
      sleep 6
    fi
  done

  # 4. Clean up temp files
  rm -f "$FRAME_FILE" /tmp/namer_image_b64.txt

  if [ -z "$RESPONSE" ] || [ "$RESPONSE" = "null" ]; then
    echo "  WARNING: No lesson name returned, skipping rename"
    continue
  fi

  # 5. Sanitize response for filename (remove problematic characters)
  SAFE_NAME=$(echo "$RESPONSE" | tr -d '[:space:]' | tr -c '[:alnum:]._-' '_')

  # 6. Rename file (append lesson name before extension)
  NEW_FILE="$DIR/${BASENAME} ${SAFE_NAME}.mp4"
  mv "$VIDEO_FILE" "$NEW_FILE"
  echo "  Renamed: $(basename "$VIDEO_FILE") → $(basename "$NEW_FILE")"
done

echo "Done."