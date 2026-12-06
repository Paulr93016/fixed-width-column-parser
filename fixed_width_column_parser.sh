#!/usr/bin/env bash
# fixed-width-column-parser: extract fields from fixed-width text by byte offsets.
#
# Sourced as a library. Provides fwc_parse and fwc_field.
#
# Design decision: we treat the input as a stream of lines and slice by byte
# offset within each line using bash's substring expansion. Bash strings are
# byte-oriented for ASCII/UTF-8 single-byte content; for multibyte content the
# offsets are byte offsets, matching the brief. We do NOT normalise line endings
# beyond stripping a trailing CR so that CRLF files parse the same as LF files.

set -euo pipefail

# fwc_parse <line> <spec...>
#
# spec format: "name:start:length"
#   start  = 0-based byte offset into the line
#   length = number of bytes to take
#
# Prints one line per field, in the order the specs were given, as "name=value".
# If start is beyond the end of the line the value is empty. If length runs past
# the end of the line the value is truncated to what is available. This matches
# how a reader of a fixed-width file would expect short trailing records to
# behave rather than erroring out.
#
# Returns 0 on success, 1 on a malformed spec, 2 if too few arguments.
# On failure nothing is printed, so callers can rely on output only when the
# exit status is 0.
fwc_parse() {
  if [ "$#" -lt 2 ]; then
    return 2
  fi

  local line="$1"
  shift

  # Strip a single trailing CR so CRLF input behaves like LF input.
  line="${line%$'\r'}"

  local out=""
  local spec name start length value
  for spec in "$@"; do
    # Split on ':' into at most three pieces. We avoid IFS word splitting on
    # the whole spec because names may in principle contain spaces.
    name="${spec%%:*}"
    local rest="${spec#*:}"
    if [ "$rest" = "$spec" ]; then
      return 1
    fi
    start="${rest%%:*}"
    length="${rest#*:}"
    if [ "$length" = "$rest" ]; then
      return 1
    fi
    if [ -z "$name" ]; then
      return 1
    fi
    # Validate that start and length are non-negative decimal integers.
    case "$start" in
      ''|*[!0-9]*) return 1 ;;
    esac
    case "$length" in
      ''|*[!0-9]*) return 1 ;;
    esac

    value="${line:$start:$length}"
    out+="$name=$value"$'\n'
  done

  # Print without a trailing blank line.
  printf '%s' "${out%$'\n'}"
  printf '\n'
  return 0
}

# fwc_field <line> <start> <length>
#
# Convenience for extracting a single field. Prints the raw bytes and nothing
# else (no trailing newline), so callers can capture it with $(...). Returns 0
# on success, 1 if start or length is not a non-negative integer.
fwc_field() {
  if [ "$#" -ne 3 ]; then
    return 1
  fi
  local line="$1"
  local start="$2"
  local length="$3"
  case "$start" in
    ''|*[!0-9]*) return 1 ;;
  esac
  case "$length" in
    ''|*[!0-9]*) return 1 ;;
  esac
  line="${line%$'\r'}"
  printf '%s' "${line:$start:$length}"
  return 0
}
