SHELL     := /bin/bash
LAB       ?= 01-landing-zone-and-state
LAB_DIR   := labs/$(LAB)
PART      ?= 01-s3-and-state
TF        := terraform -chdir=$(LAB_DIR)
PLAN_FILE := $(LAB).tfplan

.DEFAULT_GOAL := help
.PHONY: help init fmt fmt-check validate plan apply destroy test clean

help: ## List the available targets
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F ':.*## ' '{printf "%-12s %s\n", $$1, $$2}'

init: ## Initialise against remote state, using only locked provider versions
	$(TF) init -lockfile=readonly -backend-config=env.s3.tfbackend

fmt: ## Rewrite all HCL to canonical style
	terraform fmt -recursive

fmt-check: ## Fail if any HCL is not in canonical style
	terraform fmt -check -recursive

validate: fmt-check ## Check style, syntax and types
	$(TF) validate

plan: ## Write a reviewable plan file
	$(TF) plan -out=$(PLAN_FILE)

apply: ## Apply exactly the plan that was reviewed
	$(TF) apply $(PLAN_FILE)

destroy: ## Destroy the lab after an interactive confirmation
	$(TF) destroy

test: ## Run the lab's behavioural tests
	cd $(LAB_DIR) && uv run --locked pytest -v tests/verify.py

clean: ## Destroy everything one part of labs/00-terraform-basics created
	uv run --locked python labs/00-terraform-basics/clean.py $(PART)
