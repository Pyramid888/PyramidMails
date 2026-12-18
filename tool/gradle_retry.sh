#!/usr/bin/env bash
set -uo pipefail

if [ "$#" -lt 2 ]; then
  echo "Usage: gradle_retry.sh LOG_FILE COMMAND [ARGUMENTS...]"
  exit 2
fi

log_file="$1"
shift
max_attempts="${GRADLE_RETRY_ATTEMPTS:-3}"
base_delay="${GRADLE_RETRY_BASE_DELAY:-15}"

case "$max_attempts" in
  ''|*[!0-9]*|0)
    echo "GRADLE_RETRY_ATTEMPTS must be a positive integer."
    exit 2
    ;;
esac
case "$base_delay" in
  ''|*[!0-9]*)
    echo "GRADLE_RETRY_BASE_DELAY must be a non-negative integer."
    exit 2
    ;;
esac

log_dir="$(dirname "$log_file")"
mkdir -p "$log_dir"

attempt=1
while [ "$attempt" -le "$max_attempts" ]; do
  if "$@" > "$log_file" 2>&1; then
    cat "$log_file"
    exit 0
  else
    result=$?
  fi

  cat "$log_file"

  if ! grep -Eiq '429|too many requests|rate limit|read timed out|connect timed out|connection reset|temporary failure|unknownhostexception|remote host terminated|status code 5[0-9][0-9]' "$log_file"; then
    exit "$result"
  fi

  if [ "$attempt" -ge "$max_attempts" ]; then
    echo "Gradle dependency resolution failed after $attempt attempts."
    exit "$result"
  fi

  delay=$((base_delay * attempt))
  echo "Temporary Gradle repository error. Retrying in ${delay}s (attempt $((attempt + 1))/$max_attempts)."
  sleep "$delay"
  attempt=$((attempt + 1))
done

exit 1
