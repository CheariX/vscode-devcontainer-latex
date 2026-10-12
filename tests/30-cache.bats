#!/usr/bin/env bats
# Second latexmk run and minted cache

load helpers

minted_cache_state() {
  find _minted* -type f -printf '%P %T@\n' | sort
}

@test "latexmk second run is up-to-date and keeps the minted cache" {
  setup_workdir
  compile pdf minted.tex
  [ -n "$(minted_cache_state)" ]
  local before
  before=$(minted_cache_state)

  run latexmk -pdf -interaction=nonstopmode minted.tex
  [ "${status}" -eq 0 ]
  [[ ${output} == *"up-to-date"* ]]
  [ "$(minted_cache_state)" = "${before}" ]

  touch minted.tex
  compile pdf minted.tex
  assert_clean_log minted.log
  [ "$(minted_cache_state)" = "${before}" ]
}
