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

assert_pdf_lacks() { # <file.pdf> <text>
  if pdftotext "$1" - | grep -qF -- "$2"; then
    echo "# '$2' unexpectedly in the text of $1" >&2
    return 1
  fi
}

# devcontainer.metadata label as JSON: from the image (`make test` passes it via
# DEVCONTAINER_METADATA), otherwise parsed from the Containerfile (`make test-local`)
devcontainer_metadata() {
  local containerfile="${BATS_TEST_DIRNAME}/../Containerfile"
  if [[ -n ${DEVCONTAINER_METADATA:-} ]]; then
    printf '%s\n' "${DEVCONTAINER_METADATA}"
  elif [[ -f ${containerfile} ]]; then
    sed -n "/^LABEL devcontainer.metadata='/,/^]'/p" "${containerfile}" \
      | sed -e "s/^LABEL devcontainer.metadata='//" -e "s/^]'$/]/" -e 's/ *\\$//'
  else
    return 1
  fi
}

# All VS Code settings of the label, merged in order like the Dev Containers CLI
vscode_settings() {
  devcontainer_metadata | jq -e '[.[].customizations.vscode.settings // {}] | add'
}

# Run a LaTeX Workshop tool from the label like VS Code does: run_tool <tool> <file.tex>
run_tool() {
  local tool=$1 doc=${PWD}/${2%.tex} cmd arg args=()
  cmd=$(vscode_settings | jq -er --arg t "${tool}" '."latex-workshop.latex.tools"[] | select(.name == $t) | .command')
  while IFS= read -r arg; do
    arg=${arg//%DOCFILE%/${doc##*/}}
    arg=${arg//%DOC%/${doc}}
    arg=${arg//%OUTDIR%/${PWD}}
    args+=("${arg}")
  done < <(vscode_settings | jq -r --arg t "${tool}" '."latex-workshop.latex.tools"[] | select(.name == $t) | .args[]')
  if ! "${cmd}" "${args[@]}" >"${tool}.out" 2>&1; then
    echo "# tool ${tool} failed: ${cmd} ${args[*]}" >&2
    tail -50 "${tool}.out" >&2
    return 1
  fi
}

run_recipe() { # <recipe> <file.tex>
  local tool
  for tool in $(vscode_settings | jq -r --arg r "$1" '."latex-workshop.latex.recipes"[] | select(.name == $r) | .tools[]'); do
    run_tool "${tool}" "$2" || return 1
  done
}
