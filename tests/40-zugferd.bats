#!/usr/bin/env bats
# ZUGFeRD/XRechnung with the unmodified upstream demo (LaTeX-ZUGFeRD, LPPL 1.3c)

load helpers

zugferd_case() { # <engine>
  setup_workdir
  local doc=DEMO-rechnung-zugferd
  compile "$1" "${doc}.tex"
  assert_clean_log "${doc}.log"

  # format=xrechnung... -> xrechnung.xml, otherwise factur-x.xml
  run pdfdetach -list "${doc}.pdf"
  [[ ${output} == *"xrechnung.xml"* ]] || { echo "${output}" >&2; return 1; }

  mkdir attachments
  pdfdetach -saveall -o attachments "${doc}.pdf"
  grep -q '2024:1337' attachments/xrechnung.xml
  grep -q '<ram:GrandTotalAmount>1407.49<' attachments/xrechnung.xml

  pdfinfo "${doc}.pdf" | grep -qE '^PDF version: +1\.7$'
  pdfinfo -meta "${doc}.pdf" | grep -q 'pdfaid:part>3<'
}

for engine in lualatex pdf; do
  bats_test_function --description "zugferd ${engine}" -- zugferd_case "${engine}"
done
