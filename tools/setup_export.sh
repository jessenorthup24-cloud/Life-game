#!/bin/bash
# Writes Godot editor settings for Android export (used locally and in CI).
# usage: setup_export.sh <android_sdk> <java_home> <repo_dir>
mkdir -p ~/.config/godot
cat > ~/.config/godot/editor_settings-4.4.tres <<EOT
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$1"
export/android/java_sdk_path = "$2"
export/android/debug_keystore = "$3/android/debug.keystore"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
EOT
