#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Book Reader
# @raycast.mode silent

# Optional parameters:
# @raycast.icon 📖
# @raycast.packageName Reading

# Documentation:
# @raycast.description Open the web book reader (서재) over HTTPS, so the mic works for 따라읽기.
# @raycast.author grepinsight

# The server address is private, so it lives outside this public repo: one line, https://host:port
conf="$HOME/.config/book-reader/base-url"
base="$(head -n 1 "$conf" 2>/dev/null)"
if [ -z "$base" ]; then
  echo "Put the server address in ~/.config/book-reader/base-url"
  exit 1
fi

open "${base%/}/apps/book-reader/"
