# Shared helpers for all tests (via `load helpers`)

FIXTURES="${BATS_TEST_DIRNAME}/fixtures"
ENGINES="pdf xelatex lualatex"

# Must not match in any log
LOG_ERRORS='^!|LaTeX Error|Package [^ ]+ Error|undefined references|Citation .* undefined|Package minted Warning'

# Copy fixtures into a fresh temp dir: hermetic and free of
# UID issues with mounts (vscode = 1000, GitHub runner = 1001)
setup_workdir() {
  WORKDIR=$(mktemp -d "${BATS_TEST_TMPDIR}/work.XXXXXX")
  cp -r "${FIXTURES}/." "${WORKDIR}"
  cd "${WORKDIR}" || return 1
}

# Read a fixture header comment, e.g. `% engines: xelatex lualatex`
fixture_header() { # <file> <key>
  sed -n "s/^% $2: *//p" "$1"
}

fixture_engines() { # <file>
  local engines
  engines=$(fixture_header "$1" engines)
  echo "${engines:-${ENGINES}}"
}

fixture_needs() { # <file> <need>
  fixture_header "$1" needs | grep -qw "$2"
}

# compile <engine> <file.tex> [shell-escape]; engine: pdf|xelatex|lualatex
compile() {
  local engine=$1 file=$2 args=(-halt-on-error -interaction=nonstopmode -file-line-error)
  [[ ${3:-} == shell-escape ]] && args+=(-shell-escape)
  if ! latexmk "${args[@]}" "-${engine}" "${file}" >latexmk.out 2>&1; then
    echo "# latexmk -${engine} ${file} failed" >&2
    if [[ -f ${file%.tex}.log ]]; then tail -50 "${file%.tex}.log"; else tail -50 latexmk.out; fi >&2
    return 1
  fi
}

assert_clean_log() { # <file.log>
  if grep -nE "${LOG_ERRORS}" "$1" >&2; then
    echo "# Unexpected errors/warnings in $1 (see above)" >&2
    return 1
  fi
}

assert_pdf_contains() { # <file.pdf> <text>
  if ! pdftotext "$1" - | grep -qF -- "$2"; then
    echo "# '$2' missing from the text of $1" >&2
    return 1
  fi
}

assert_pdf_font() { # <file.pdf> <font>
  if ! pdffonts "$1" | grep -qF -- "$2"; then
    echo "# Font '$2' not embedded in $1:" >&2
    pdffonts "$1" >&2
    return 1
  fi
}
