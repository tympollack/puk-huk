#!/bin/bash

# Exit immediately if a command exits with a non-zero status
set -e

echo "Setting up Vercel environment for Flutter..."

# 1. Download and extract the Flutter SDK if not already present
if [ ! -d "flutter" ]; then
  echo "Downloading Flutter SDK..."
  git clone https://github.com/flutter/flutter.git -b stable
fi

export PATH="$PATH:`pwd`/flutter/bin"

# 2. Generate the .env file from Vercel's environment variables
echo "Generating .env file..."
cat << EOF > .env
SUPABASE_URL=$SUPABASE_URL
SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY
EOF

GUEST_PLAY_OVERRIDE=""
for var_name in ENABLE_GUEST_PLAY ALLOW_GUEST_PLAY SUPABASE_ANONYMOUS_AUTH; do
  var_val="${!var_name}"
  trimmed_val="$(printf '%s' "$var_val" | tr -d '[:space:]')"
  if [ -n "$trimmed_val" ]; then
    GUEST_PLAY_OVERRIDE="$trimmed_val"
    echo "$var_name=$trimmed_val" >> .env
    break
  fi
done

# 3. Generate Freezed & Riverpod code
echo "Generating code with build_runner..."
flutter pub get
dart run build_runner build --delete-conflicting-outputs

# 4. Build the Flutter web app
echo "Building Flutter web app..."
if [ -n "$GUEST_PLAY_OVERRIDE" ]; then
  flutter build web --release --dart-define="ENABLE_GUEST_PLAY=$GUEST_PLAY_OVERRIDE"
else
  flutter build web --release
fi

echo "Build complete!"

echo "Emitting standardized /api/health telemetry..."
npx --yes --package=@digitalcanopy/health sunshade-health-emit \
  --app-id puk-huk \
  --display-name "Puk Huk" \
  --out build/web/api/health.json
