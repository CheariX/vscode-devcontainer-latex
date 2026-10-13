#!/usr/bin/env bats
# LaTeX Workshop recipes from the devcontainer.metadata label, run with the label's arguments

load helpers

setup() {
  devcontainer_metadata >/dev/null || skip "label not available (neither DEVCONTAINER_METADATA nor Containerfile)"
}

@test "recipes: first recipe is plain latexmk, all tools exist" {
  vscode_settings | jq -e '
    ."latex-workshop.latex.recipes"[0] == {name: "latexmk", tools: ["latexmk"]}
    and ([."latex-workshop.latex.tools"[].name] as $tools
         | all(."latex-workshop.latex.recipes"[].tools[]; IN($tools[])))'
}

@test "recipe latexmk: exam without answers" {
  setup_workdir
  run_recipe latexmk exam-solution.tex
  assert_clean_log exam-solution.log
  assert_pdf_contains exam-solution.pdf MARKER-exam-solution
  assert_pdf_lacks exam-solution.pdf ANSWER-exam-solution
  [ ! -e exam-solution-Solution.pdf ]
}

@test "recipe latexmk (solution): exam with answers in <name>-Solution.pdf" {
  setup_workdir
  run_recipe "latexmk (solution)" exam-solution.tex
  assert_clean_log exam-solution-Solution.log
  assert_pdf_contains exam-solution-Solution.pdf ANSWER-exam-solution
  [ ! -e exam-solution.pdf ]
}

@test "recipe latexmk (document + solution): exam builds both PDFs" {
  setup_workdir
  run_recipe "latexmk (document + solution)" exam-solution.tex
  assert_pdf_lacks exam-solution.pdf ANSWER-exam-solution
  assert_pdf_contains exam-solution-Solution.pdf ANSWER-exam-solution
}

@test "recipe latexmk (document + solution): standard document without solutions still builds" {
  setup_workdir
  run_recipe "latexmk (document + solution)" biblatex.tex
  for job in biblatex biblatex-Solution; do
    assert_clean_log "${job}.log"
    assert_pdf_contains "${job}.pdf" MARKER-biblatex
  done
}

@test "negative: unknown recipe tool fails" {
  setup_workdir
  run run_tool does-not-exist exam-solution.tex
  [ "${status}" -ne 0 ]
}
