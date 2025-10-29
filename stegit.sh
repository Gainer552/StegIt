#!/usr/bin/env bash
# stego.sh - simple cross-file steganography (embed + steganalysis/view)
# Usage: ./stego.sh
# Requires: bash, base64, grep, perl, stat, od, awk, tail, dd (standard coreutils)

set -euo pipefail

BEGIN_MARKER="--==STEGANOGRAPHY:BEGIN:STEG_MAGIC_V1==--"
END_MARKER="--==STEGANOGRAPHY:END:STEG_MAGIC_V1==--"

mktemp_or() {
  mktemp "$@" 2>/dev/null || (printf '%s\n' "$@" > /dev/null; echo "/tmp/stego.$$")
}

prompt() {
  local msg="$1"
  read -r -p "$msg" REPLY
  echo "$REPLY"
}

embed() {
  local target payload_src payload_tmp b64tmp encrypted answer save_to
  echo
  printf "Embed mode — add hidden data to a file\n\n"

  read -r -p "Target file (path): " target
  if [[ ! -e "$target" ]]; then
    echo "Target does not exist. Aborting."; return 1
  fi

  echo "Do you want to provide the secret as: "
  echo "  1) inline text"
  echo "  2) a file path"
  read -r -p "Choose 1 or 2: " choice

  payload_tmp=$(mktemp)
  trap 'rm -f "$payload_tmp"' RETURN

  if [[ "$choice" == "1" ]]; then
    echo "Enter/paste your secret. End with CTRL-D on new line."
    cat > "$payload_tmp"
  else
    read -r -p "Path to secret file: " payload_src
    if [[ ! -e "$payload_src" ]]; then
      echo "Secret file not found. Aborting."; return 1
    fi
    cp -- "$payload_src" "$payload_tmp"
  fi

  echo
  read -r -p "Optional: encrypt the payload with gpg? (y/N): " answer
  if [[ "${answer,,}" == "y" ]]; then
    if ! command -v gpg >/dev/null 2>&1; then
      echo "gpg not found. Install gpg or decline encryption."
    else
      read -r -p "Encrypt symmetrically (passphrase) or asymmetric (r) [s/r]: " mode
      if [[ "${mode,,}" == "r" ]]; then
        read -r -p "Recipient key (gpg id/email): " recip
        gpg --batch --yes -o "${payload_tmp}.gpg" --encrypt -r "$recip" "$payload_tmp"
      else
        gpg --batch --yes -o "${payload_tmp}.gpg" --symmetric "$payload_tmp"
      fi
      mv "${payload_tmp}.gpg" "$payload_tmp"
      echo "Payload encrypted with gpg and ready."
    fi
  fi

  # Base64 encode (single-line)
  b64tmp=$(mktemp)
  trap 'rm -f "$b64tmp" "$payload_tmp"' RETURN
  base64 --wrap=0 "$payload_tmp" > "$b64tmp"

  # Append marker + payload to target file (binary-safe)
  {
    printf "\n%s\n" "$BEGIN_MARKER"
    cat "$b64tmp"
    printf "\n%s\n" "$END_MARKER"
  } >> "$target"

  echo
  echo "Embedded payload into: $target"
  echo "BEGIN marker: $BEGIN_MARKER"
  echo "END marker:   $END_MARKER"
  echo "To view the payload, run this script and choose option 2 (Steganalysis -> view)."
}

extract_and_show() {
  local file="$1"
  # Use perl to safely capture between markers (binary-safe)
  # prints the base64 blob only
  perl -0777 -ne '
    if (/(--==STEGANOGRAPHY:BEGIN:STEG_MAGIC_V1==--)\r?\n(.*?)\r?\n(--==STEGANOGRAPHY:END:STEG_MAGIC_V1==--)/s) {
      print $2;
    }' "$file"
}

entropy_calc() {
  local file="$1"
  # Simple Shannon entropy on bytes (0-255) - approximate
  # produce entropy in bits/byte
  od -An -v -t u1 "$file" | tr -s ' ' '\n' | awk '
  BEGIN { tot=0; for(i=0;i<256;i++) cnt[i]=0; }
  /^[0-9]+$/ { cnt[$1]++; tot++; }
  END {
    if (tot==0) { print "0 (empty)"; exit; }
    e=0;
    for(i=0;i<256;i++) {
      if (cnt[i]>0) {
        p = cnt[i]/tot;
        e += -p * (log(p)/log(2));
      }
    }
    printf "%.6f bits/byte (Shannon entropy)\n", e;
  }'
}

steganalysis() {
  local file="$1"
  if [[ ! -e "$file" ]]; then
    echo "File not found: $file"; return 1
  fi

  echo "Running steganalysis on: $file"
  echo

  # 1) Look for marker(s)
  if grep -aob -- "$BEGIN_MARKER" "$file" >/dev/null 2>&1; then
    echo "Marker(s) found:"
    grep -aob -- "$BEGIN_MARKER" "$file" | while IFS=: read -r offset _ ; do
      printf "  BEGIN marker @ byte offset: %s\n" "$offset";
    done
    echo
    # Extract the base64 blob
    b64blob=$(extract_and_show "$file" || true)
    if [[ -z "$b64blob" ]]; then
      echo "Could not extract base64 blob (maybe corrupted)."
    else
      # compute size etc.
      b64_bytes=$(printf "%s" "$b64blob" | wc -c)
      payload_bytes=$(printf "%s" "$b64blob" | base64 -d 2>/dev/null | wc -c || echo "unknown (decoding failed)")
      printf "Embedded base64 size: %s bytes\n" "$b64_bytes"
      printf "Decoded payload size (approx): %s bytes\n" "$payload_bytes"
      echo
      read -r -p "View decoded payload in terminal? (y/N): " ans
      if [[ "${ans,,}" == "y" ]]; then
        printf "\n----- BEGIN HIDDEN PAYLOAD (decoded) -----\n\n"
        printf "%s" "$b64blob" | base64 -d 2>/dev/null || echo "[decoding failed: maybe encrypted or corrupted]"
        printf "\n\n----- END PAYLOAD -----\n\n"
      else
        read -r -p "Save decoded payload to file? (enter path or leave blank to skip): " save_to
        if [[ -n "$save_to" ]]; then
          printf "%s" "$b64blob" | base64 -d > "$save_to" 2>/dev/null || echo "[warning: decoding failed or file may be encrypted/corrupted]"
          echo "Saved to $save_to"
        fi
      fi
    fi
  else
    echo "No stego marker ($BEGIN_MARKER) found."
  fi

  echo
  # 2) Heuristics: check for trailing data / appended bytes after typical 'file' footprint
  file_size=$(stat -c%s "$file")
  echo "File size: $file_size bytes"

  # If marker found, report the offset of BEGIN and END and distance
  begin_off=$(grep -aob -- "$BEGIN_MARKER" "$file" | tail -n1 | cut -d: -f1 || true)
  end_off=$(grep -aob -- "$END_MARKER" "$file" | tail -n1 | cut -d: -f1 || true)
  if [[ -n "$begin_off" && -n "$end_off" ]]; then
    echo "BEGIN marker offset: $begin_off"
    echo "END marker offset:   $end_off"
    # Payload region length (approx): from begin to end plus marker lengths
    bytes_after_begin=$(( file_size - begin_off ))
    echo "Bytes from BEGIN marker to EOF: $bytes_after_begin"
  fi

  echo
  read -r -p "Compute entropy of entire file? (may be slow for big files) (y/N): " entans
  if [[ "${entans,,}" == "y" ]]; then
    echo "Computing entropy (this may take a while for large files)..."
    entropy_calc "$file"
  fi

  echo
  echo "Additional hints:"
  echo " - If the payload decode fails, it may be encrypted. Try gpg decryption if you know a key/passphrase."
  echo " - Appended marked base64 blobs are detectable by searching for the BEGIN marker; more advanced stego hides without markers and requires statistical detection."
}

# ------------------------
# Main menu (case statement)
# ------------------------
cat <<EOF
Steganography utility (BASH)
Options:
  1) Embed
  2) Steganalysis (view/extract + heuristics)
  q) Quit
EOF

read -r -p $'\nSelect option (1/2/q): ' opt
case "$opt" in
  1)
    embed
    ;;
  2)
    echo
    read -r -p "Path to file to analyze: " f
    steganalysis "$f"
    ;;
  q|Q|quit|exit)
    echo "Bye."; exit 0
    ;;
  *)
    echo "Unknown option."; exit 2
    ;;
esac