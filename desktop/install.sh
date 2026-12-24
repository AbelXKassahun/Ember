#!/usr/bin/env bash
# Builds Ember and installs it for this user. Run it again to update.
# Your tasks live in ~/.local/share/ember and are never touched.
set -euo pipefail
cd "$(dirname "$0")"

[[ "${1:-}" == "--no-build" ]] || flutter build linux --release

data="${XDG_DATA_HOME:-$HOME/.local/share}"
app="$data/ember-app"

# Copy next to the old one, then swap, so a failed copy leaves the old app working.
rm -rf "$app.new"
mkdir -p "$data/applications" "$data/icons/hicolor/512x512/apps" "$HOME/.local/bin"
cp -r build/linux/x64/release/bundle "$app.new"
rm -rf "$app"
mv "$app.new" "$app"

cp linux/icon.png "$data/icons/hicolor/512x512/apps/com.abelkassahun.ember.png"
ln -sf "$app/ember" "$HOME/.local/bin/ember"
cat > "$data/applications/com.abelkassahun.ember.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Ember
GenericName=Week Planner
Comment=Plan your week and track your habits
Exec=$app/ember
Icon=com.abelkassahun.ember
Terminal=false
Categories=Office;Calendar;
Keywords=tasks;todo;habits;calendar;planner;week;
StartupWMClass=com.abelkassahun.ember
EOF
update-desktop-database "$data/applications" 2>/dev/null || true
echo "Ember is installed. Open it from your app menu."
