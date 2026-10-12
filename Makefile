IMG ?= vscode-devcontainer-latex:test
PLATFORM ?=
# For Podman: make DOCKER=podman ...
DOCKER ?= docker
BATS_FLAGS ?= --timing

.PHONY: build test test-local check

build:
	$(DOCKER) build $(if $(PLATFORM),--platform $(PLATFORM)) -f Containerfile -t $(IMG) .

# test deliberately does not build: CI uses it to test a pulled image by digest
test:
	$(DOCKER) run --rm -u vscode -v "$(CURDIR)/tests:/tests:ro,z" $(IMG) bats $(BATS_FLAGS) -r /tests

# Inside the dev container
test-local:
	bats $(BATS_FLAGS) -r tests

check: build test
