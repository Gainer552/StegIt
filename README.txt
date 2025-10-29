
StegIt — README

Overview

StegIt is a lightweight, practical steganography utility implemented in Bash.
It provides a simple, file-agnostic way to embed secret payloads into arbitrary
files by appending a delimited, base64-encoded blob. It also includes a
steganalysis option to detect and extract embedded payloads.

StegIt is intended for authorized testing, defensive research, training, and
automation tasks. Always obtain permission before using this tool against
systems or data you do not own.

Key Features

- Embed arbitrary text or file payloads into any target file.
- Optional GPG encryption for payload confidentiality before embedding.
- View or extract embedded payloads via steganalysis mode.
- Simple, robust marker-based embedding for reliable extraction.
- Entropy heuristic and marker-offset reporting to assist detection.
- Minimal dependencies; runs with standard Unix tools (bash, base64, gpg optional).

How It Works (high-level)

1. You provide a target file and a secret payload (inline text or file).
2. Optionally the payload is encrypted with GPG (symmetric or asymmetric).
3. The payload is base64-encoded and appended to the target file between
   clear BEGIN/END markers for robust extraction.
4. The steganalysis/view feature looks for the marker, extracts the base64
   blob, decodes it, and optionally displays or saves the payload.

Design Notes & Tradeoffs

- Marker-based embedding is intentionally obvious and easy to extract; it
  trades stealth for robustness and simplicity. For stealthier embedding
  (e.g., LSB in images, spread-spectrum), use purpose-built tools or
  advanced implementations.
- Appending data increases file size and may break cryptographic signatures,
  certain file-type checks, or strict format parsers. Do not use on files
  that must remain byte-for-byte unchanged for integrity reasons.
- Always encrypt sensitive payloads before embedding if secrecy matters.
- For real adversary-level stealth testing, remove readable markers and
  consider distributed embedding. This script does not implement those modes
  by default.

Requirements

- bash (POSIX-compatible)
- coreutils (stat, dd, od, awk, grep, sed, printf, tail, etc.)
- base64 (GNU coreutils or equivalent)
- perl (for robust binary-safe extraction)
- Optional: gpg for encryption support

Installation

1. Save the script as stegit.sh and place it in a directory on your PATH,
   or run it directly.
2. Make it executable: chmod +x stegit.sh

Usage

Run the script and follow the interactive menu: ./stegit.sh

Menu options:
  1) Embed       -- Embed secret payload into a target file
  2) Steganalysis-- Detect, view, and extract embedded payloads
  q) Quit

Example: Embed text into an image
$ ./stegit.sh
Select option (1/2/q): 1
Target file (path): image.jpg
Choose 1 or 2: 1
Enter/paste your secret. End with CTRL-D on new line.
My secret message
^D
Optional: encrypt the payload with gpg? (y/N): n

Result:
The script appends a base64-encoded payload to image.jpg between BEGIN/END markers.
To extract, run option 2 on image.jpg.

Example: Extracting a payload
$ ./stegit.sh
Select option (1/2/q): 2
Path to file to analyze: image.jpg
If a marker is found the script will offer to display or save the decoded payload.

Markers & Format
This script uses the following human-readable markers to delimit embedded data:

  BEGIN_MARKER = --==STEGANOGRAPHY:BEGIN:STEG_MAGIC_V1==--
  END_MARKER   = --==STEGANOGRAPHY:END:STEG_MAGIC_V1==--

Between the markers the payload is stored as base64 (single-line, no wraps).
If you change the markers, ensure both embed and extraction logic are updated.

Security Guidance
- Encrypt payloads with GPG for confidentiality (`gpg --symmetric` or `gpg -e -r <recipient>`).
- Keep good operational security for any secret material (passwords, private keys,
  credentials). StegIt is not a key-management solution.
- Be aware that appended data can be discovered by simple string searches or file
  inspection. For sensitive threat emulation, increase sophistication.

Example development layout
--------------------------
stegit/
├─ stegit.sh
├─ README.txt         <-- this file
├─ examples/
│  ├─ sample-secret.txt
│  └─ sample-image.jpg
└─ docs/
   └─ advanced-stego.md

Legal Disclaimer

BY USING StegIt (THE "SOFTWARE") YOU AGREE TO THE FOLLOWING TERMS. IF YOU DO NOT AGREE,
DO NOT USE THE SOFTWARE.

1. Authorized Use Only: You must have explicit authorization to run this software
   on any system or data you do not own. Using StegIt on systems, networks, or
   data without permission may violate laws and regulations in your jurisdiction
   and could result in civil and criminal penalties.

2. No Warranty: THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
   EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
   MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.

3. Limitation of Liability: IN NO EVENT SHALL THE AUTHOR(S) OR DISTRIBUTORS BE
   LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF
   CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE
   SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

4. Operational Responsibility: It is your responsibility to ensure compliance with
   applicable laws, organizational policies, and ethical guidelines. The author
   does not endorse or support malicious, illegal, or unauthorized use.

5. Export & Privacy: You are responsible for complying with export control,
   privacy, and data protection laws that may apply to the data you embed,
   transmit, or store.