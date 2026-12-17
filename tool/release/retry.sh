#!/usr/bin/env bash
# Runs a command, and runs it again if it fails: three attempts in all. CI uses
# it for the builds, whose package build hooks download prebuilt libraries
# (sqlite3's, from GitHub) and now and then fail to.
#
# Usage: tool/release/retry.sh <command> [argument...]
# RETRY_DELAY is the wait in seconds before the second attempt; it doubles
# before the third.
set -u

attempts=3
delay=${RETRY_DELAY:-30}

for ((attempt = 1; ; attempt++)); do
  "$@" && exit 0
  status=$?
  if ((attempt == attempts)); then
    exit "$status"
  fi
  # The arguments are not printed: they can hold keys.
  echo "::warning::$1 failed (attempt $attempt of $attempts); retrying in ${delay}s."
  sleep "$delay"
  delay=$((delay * 2))
done
