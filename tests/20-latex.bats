#!/usr/bin/env bats
# Matrix engine x shell-escape x fixture. Header comments in the fixtures:
#   % engines: <engines>   default: pdf xelatex lualatex
#   % needs: shell-escape  build only with -shell-escape
#   % expect: <text>       must appear in the PDF text (in addition to MARKER-<name>)
#   % font: <name>         must be embedded according to pdffonts

load helpers

latex_case() { # <fixture> <engine> <shell-escape|restricted>
  local name=$1 engine=$2 mode=$3 line
  setup_workdir
  compile "${engine}" "${name}.tex" "${mode}"
  assert_clean_log "${name}.log"
  assert_pdf_contains "${name}.pdf" "MARKER-${name}"
  while IFS= read -r line; do
    assert_pdf_contains "${name}.pdf" "${line}"
  done < <(fixture_header "${name}.tex" expect)
  while IFS= read -r line; do
    assert_pdf_font "${name}.pdf" "${line}"
  done < <(fixture_header "${name}.tex" font)
}

for fixture in "${FIXTURES}"/*.tex; do
  name=$(basename "${fixture}" .tex)
  # ltex-* and the ZUGFeRD demo have their own tests
  [[ ${name} == ltex-* || ${name} == DEMO-* ]] && continue
  for engine in $(fixture_engines "${fixture}"); do
    for mode in restricted shell-escape; do
      [[ ${mode} == restricted ]] && fixture_needs "${fixture}" shell-escape && continue
      bats_test_function --description "${name} ${engine} ${mode}" -- latex_case "${name}" "${engine}" "${mode}"
    done
  done
done

# Negative tests: the checks must actually detect errors

@test "negative: undefined citation is detected" {
  setup_workdir
  sed 's/knuth1984/does-not-exist/' biblatex.tex >broken.tex
  compile pdf broken.tex
  run assert_clean_log broken.log
  [ "${status}" -ne 0 ]
}

@test "negative: undefined control sequence fails the build" {
  setup_workdir
  printf '%s\n' '\documentclass{article}' '\begin{document}' '\undefinedmacro' '\end{document}' >broken.tex
  run compile pdf broken.tex
  [ "${status}" -ne 0 ]
}

@test "negative: missing marker is detected" {
  setup_workdir
  compile pdf hyperref.tex
  run assert_pdf_contains hyperref.pdf MARKER-does-not-exist
  [ "${status}" -ne 0 ]
}
