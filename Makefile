#
# Makefile - Run, check and test the Factory Data GUI
#
# Author:  Sandesh Ghimire <sandesh@soccentric.com>
#
#   make gui       launch the GUI (factory_data_gui.py)
#   make deps      install the dependencies (PySide6) in the virtualenv
#   make venv      create the virtualenv only
#   make check     byte-compile the GUI and the core
#   make test      run the Python tests
#   make lint      ruff check
#   make build     build the package for the current OS (alias for dist)
#   make dist      build the package for the current OS (packaging/)
#   make clean     remove build and packaging artifacts
#   make samples   regenerate examples/*.csv from the built-in samples
#   make help      list these targets
#
# The interpreter is the project virtualenv when it exists and the system
# Python otherwise: Windows puts it in $(VENV)/Scripts/python.exe, macOS and
# Linux in $(VENV)/bin/python.  Override it with `make PYTHON=...`.
#

# Windows: run every recipe under Git's POSIX sh, also from cmd.exe or
# PowerShell with only Git\cmd on PATH. Otherwise native make falls back to
# cmd.exe, which cannot run the recipes (quotes, pipes, find, rm -rf), and
# `sh scripts/...` is not found. Git's usr\bin goes first on PATH so find,
# sort and friends are the POSIX tools, not the Windows ones of the same name.
ifeq ($(OS),Windows_NT)
ifneq ($(origin SHELL),command line)
GIT_USR_BIN := $(firstword \
  $(if $(wildcard C:/Program?Files/Git/usr/bin/sh.exe),C:/Program?Files/Git/usr/bin) \
  $(if $(wildcard $(subst \,/,$(LOCALAPPDATA))/Programs/Git/usr/bin/sh.exe),$(subst \,/,$(LOCALAPPDATA))/Programs/Git/usr/bin) \
  $(if $(wildcard C:/msys64/usr/bin/sh.exe),C:/msys64/usr/bin))
ifneq ($(GIT_USR_BIN),)
SHELL := $(subst ?, ,$(GIT_USR_BIN))/sh.exe
export PATH := $(subst /,\,$(subst ?, ,$(GIT_USR_BIN)));$(PATH)
endif
endif
endif

VENV ?= .venv

# The OS selects the interpreter layout and the packaging script.  uname is
# only asked on macOS and Linux; Windows sets OS=Windows_NT in the environment.
ifeq ($(OS),Windows_NT)
VENV_PYTHON := $(VENV)/Scripts/python.exe
SYS_PYTHON  ?= python
DIST_CMD = powershell -NoProfile -ExecutionPolicy Bypass -File packaging/build-windows.ps1
else
VENV_PYTHON := $(VENV)/bin/python
SYS_PYTHON  ?= python3
ifeq ($(shell uname -s),Darwin)
DIST_CMD = bash packaging/build-macos.sh
else
DIST_CMD = bash packaging/build-linux.sh
endif
endif

# Recursively expanded: a target that builds the venv is seen by the targets
# that run after it, and PYTHON from the environment or the command line wins.
PYTHON ?= $(or $(wildcard $(VENV_PYTHON)),$(SYS_PYTHON))

.PHONY: all rebuild gui deps venv check test lint build dist clean samples help

gui: check
	"$(PYTHON)" factory_data_gui.py

$(VENV_PYTHON):
	"$(SYS_PYTHON)" -m venv --system-site-packages $(VENV)

venv: $(VENV_PYTHON)

deps: $(VENV_PYTHON)
	"$(PYTHON)" -m pip install -r requirements.txt

check:
	"$(PYTHON)" -m py_compile factory_data_gui.py $(wildcard core/*.py) $(wildcard gui/*.py)

test: check
	"$(PYTHON)" -m pytest -q tests

lint:
	"$(PYTHON)" -m ruff check .

# The packaging scripts are the build; see packaging/README.md.  The version
# they read from gui/window.py names the bundle and the artifact.
dist: check
	PYTHON="$(PYTHON)" $(DIST_CMD)

build: dist

all: build

rebuild: clean
	@"$(MAKE)" --no-print-directory build

clean:
	rm -rf build dist

samples:
	"$(PYTHON)" -c "from core.generators import GENERATORS; \
	[open('examples/%s.csv' % k, 'w', encoding='utf-8', newline='\n').write(g.sample()) \
	for k, g in GENERATORS.items()]"

.DEFAULT_GOAL := help

help:
	@sed -n "/^#   make/p" Makefile | sed "s/^#//"

# Host prerequisites. Docker is installed if missing; buildx and toolchains
# are fetched through Docker into $$HOME.
.PHONY: setup docker-install
setup: docker-install ## Prepare host: Docker (installed if missing), buildx, emulation
	@docker buildx version >/dev/null 2>&1 || { \
		echo "Installing docker buildx plugin into $$HOME/.docker/cli-plugins..."; \
		mkdir -p "$$HOME/.docker/cli-plugins" && \
		c=$$(docker create docker/buildx-bin /buildx) && \
		docker cp "$$c:/buildx" "$$HOME/.docker/cli-plugins/docker-buildx" && \
		docker rm "$$c" >/dev/null; }
	@echo "Host is ready."

docker-install: ## Install Docker if missing, add the user to docker group, verify access
	@bash scripts/docker-install.sh

# Containerised build/test/lint (no host Python packages, no sudo).
.PHONY: ci-image docker-image docker-build docker-test docker-lint
ci-image: docker-install ## Build the CI container if missing (docker/ci.Dockerfile)
	@docker image inspect factory-data-gui-ci >/dev/null 2>&1 || docker build -t factory-data-gui-ci -f docker/ci.Dockerfile docker

docker-image: ci-image ## Alias: build the CI Docker image only if missing

docker-build: ci-image ## Run make build inside the CI container
	docker run --rm -u $$(id -u):$$(id -g) -e HOME=/tmp -e QT_QPA_PLATFORM=offscreen -v $(CURDIR):$(CURDIR) -w $(CURDIR) factory-data-gui-ci make build

docker-test: ci-image ## Run make test inside the CI container
	docker run --rm -u $$(id -u):$$(id -g) -e HOME=/tmp -e QT_QPA_PLATFORM=offscreen -v $(CURDIR):$(CURDIR) -w $(CURDIR) factory-data-gui-ci make test

docker-lint: ci-image ## Run make lint inside the CI container
	docker run --rm -u $$(id -u):$$(id -g) -e HOME=/tmp -e QT_QPA_PLATFORM=offscreen -v $(CURDIR):$(CURDIR) -w $(CURDIR) factory-data-gui-ci make lint

# Standard fleet target: run the same stages as .basecamp.yml locally.
.PHONY: ci
ci: ## Run the Basecamp pipeline stages locally (setup, build, test, lint)
	@./bootstrap.sh

# Release targets (moved here from the old .gitlab-ci.yml so .basecamp.yml is the single CI definition).
.PHONY: package release
package: build
	@mkdir -p dist
	files="factory_data_gui.py factory_data_cli.py core gui requirements.txt README.md LICENSE"; if [ -n "$$(ls -A dist 2>/dev/null)" ]; then files="$$files dist"; fi; python3 ci/package.py --name factory-data-gui --version "$$(ci/version.sh)" $$files

release: package
	@[ -n "$$GITHUB_RELEASE_TOKEN" ] || { echo "release: GITHUB_RELEASE_TOKEN is not set"; exit 1; }
	GITHUB_TOKEN="$$GITHUB_RELEASE_TOKEN" python3 ci/github_release.py --tag "$$(git describe --tags --abbrev=0 2>/dev/null || echo v$$(ci/version.sh))" --version "$$(ci/version.sh)" dist/*
