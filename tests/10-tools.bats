#!/usr/bin/env bats
# Tools in the image: versions, paths, dictionaries, LTeX+

load helpers

@test "TeX Live is the upstream installation under /usr/local/texlive" {
  run tlmgr --version
  [ "${status}" -eq 0 ]
  [[ ${output} == *"installation: /usr/local/texlive/"* ]]
  for tool in pdflatex xelatex lualatex latexmk biber latexminted; do
    [ "$(command -v "${tool}")" = "/usr/local/texlive/bin/${tool}" ]
  done
}

@test "login shell finds the same TeX Live" {
  run bash -l -c 'command -v pdflatex'
  [ "${output}" = "/usr/local/texlive/bin/pdflatex" ]
}

@test "biber runs" {
  biber --version
}

@test "latexminted is new enough and trusted for restricted shell escape" {
  run latexminted --version
  [ "${status}" -eq 0 ]
  # latexminted >= 0.7.0 (0.6.0 is broken with argparse in Python 3.14)
  local version
  version=$(sed -n 's/^latexminted \([0-9.]*\).*/\1/p' <<<"${output}")
  printf '%s\n' 0.7.0 "${version}" | sort -VC
  kpsewhich -var-value shell_escape_commands | tr , '\n' | grep -qx latexminted
}

@test "required LaTeX packages are installed" {
  for file in minted.sty zugferd.sty zugferd-invoice.sty svg.sty biblatex.sty fontspec.sty; do
    kpsewhich "${file}" >/dev/null || { echo "# ${file} is missing" >&2; return 1; }
  done
}

@test "TeX Live fonts are visible to fontconfig" {
  fc-list | grep -qi 'Latin Modern Roman'
  fc-list | grep -qi 'TeX Gyre Pagella'
}

@test "hunspell de_DE" {
  [ -z "$(echo Haus | hunspell -d de_DE -l)" ]
  [ "$(echo Hauss | hunspell -d de_DE -l)" = "Hauss" ]
}

@test "hunspell en_US" {
  [ -z "$(echo house | hunspell -d en_US -l)" ]
  [ "$(echo housse | hunspell -d en_US -l)" = "housse" ]
}

@test "inkscape converts SVG to PDF" {
  setup_workdir
  HOME=${WORKDIR} inkscape logo.svg --export-type=pdf
  [ -s logo.pdf ]
}

@test "pandoc converts Markdown to PDF" {
  setup_workdir
  printf '# Titel\n\nMARKER-pandoc\n' >t.md
  pandoc t.md -o t.pdf
  assert_pdf_contains t.pdf MARKER-pandoc
}

@test "ltex-ls-plus runs" {
  ltex-ls-plus --version
}

# ltex-cli-plus exit codes: 0 = no findings, 3 = findings, 1 = exception

@test "ltex-cli-plus accepts a clean document" {
  setup_workdir
  run ltex-cli-plus ltex-clean.tex
  echo "${output}"
  [ "${status}" -eq 0 ]
}

@test "ltex-cli-plus reports typos" {
  setup_workdir
  run ltex-cli-plus ltex-typo.tex
  echo "${output}"
  [ "${status}" -eq 3 ]
  [[ ${output} == *"sentense"* ]]
}

@test "ltex-cli-plus checks German with de-DE configuration" {
  setup_workdir
  echo '{"language": "de-DE"}' >de.json
  run ltex-cli-plus --client-configuration=de.json ltex-de.tex
  echo "${output}"
  [ "${status}" -eq 0 ]
  # Cross-check: with the default language en-US the same text is full of findings
  run ltex-cli-plus ltex-de.tex
  [ "${status}" -eq 3 ]
}
