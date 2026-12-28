# ===== Config =====
REGISTRY ?= ghcr.io
OWNER    ?= dj-3dub
NAME     ?= aws-f1-static-site
IMAGE    ?= $(REGISTRY)/$(OWNER)/$(NAME)

# default tags
GIT_SHA  := $(shell git rev-parse --short HEAD 2>/dev/null || echo dev)
TAG      ?= $(GIT_SHA)
LATEST   ?= latest

PLATFORMS ?= linux/amd64,linux/arm64
PORT      ?= 8080

# ===== Helpers =====
DOCKER   ?= docker
COMPOSE  ?= docker compose
CURL     ?= curl

# Pretty output
grn := \\033[32m
cyn := \\033[36m
ylw := \\033[33m
rst := \\033[0m

.PHONY: help build run stop logs clean dev publish publish-latest publish-multi verify login buildx

help:
	@echo "$(cyn)Targets$(rst)"
	@echo "  $(grn)build$(rst)            Build image: $(IMAGE):$(TAG)"
	@echo "  $(grn)run$(rst)              Run container on http://localhost:$(PORT)"
	@echo "  $(grn)stop$(rst)             Stop the running container"
	@echo "  $(grn)logs$(rst)             Tail container logs"
	@echo "  $(grn)verify$(rst)           Check that / responds (retries, fails if the site is down)"
	@echo "  $(grn)clean$(rst)            Remove dangling images"
	@echo "  $(grn)dev$(rst)              Serve ./website with local nginx on http://localhost:8081"
	@echo "  $(grn)login$(rst)            Login to GHCR using environment GITHUB_TOKEN or ghcr PAT"
	@echo "  $(grn)publish$(rst)          Push single-arch image: $(IMAGE):$(TAG)"
	@echo "  $(grn)publish-latest$(rst)   Tag + push :latest"
	@echo "  $(grn)buildx$(rst)           Create/use buildx builder"
	@echo "  $(grn)publish-multi$(rst)    Multi-arch push ($(PLATFORMS)) -> $(IMAGE):$(TAG) + :latest"
	@echo ""
	@echo "$(ylw)Variables$(rst)  (override like: make build TAG=v1.0.0)"
	@echo "  REGISTRY=$(REGISTRY) OWNER=$(OWNER) NAME=$(NAME) IMAGE=$(IMAGE)"
	@echo "  TAG=$(TAG) LATEST=$(LATEST) PLATFORMS=$(PLATFORMS) PORT=$(PORT)"

# Build the local image
build:
	@echo "$(grn)[build]$(rst) $(IMAGE):$(TAG)"
	$(DOCKER) build -t $(IMAGE):$(TAG) .

# Run the container (hardened for read-only rootfs)
# NGINX needs writable /var/run and /var/cache -> tmpfs them.
run:
	@echo "$(grn)[run]$(rst) http://localhost:$(PORT)"
	-$(DOCKER) rm -f $(NAME) >/dev/null 2>&1 || true
	$(DOCKER) run --name $(NAME) -d \
		-p $(PORT):80 \
		--read-only \
		--tmpfs /var/run:rw,noexec,nosuid,size=16m \
		--tmpfs /var/cache/nginx:rw,noexec,nosuid,size=32m \
		$(IMAGE):$(TAG)
	@$(MAKE) verify --no-print-directory

stop:
	@echo "$(grn)[stop]$(rst)"
	-$(DOCKER) rm -f $(NAME) || true

logs:
	$(DOCKER) logs -f $(NAME)

verify:
	@echo "$(grn)[verify]$(rst) GET /"
	@for i in 1 2 3 4 5 6 7 8 9 10; do \
		if out=$$($(CURL) -fsSI --max-time 3 http://localhost:$(PORT) 2>&1); then \
			echo "$$out"; exit 0; \
		fi; \
		sleep 1; \
	done; \
	echo "$(ylw)[verify] failed:$(rst) $$out"; exit 1

clean:
	@echo "$(grn)[clean]$(rst)"
	-$(DOCKER) image prune -f

# Compose-based local dev (docker-compose.local.yml, port 8081)
dev:
	@echo "$(grn)[dev]$(rst) compose up"
	$(COMPOSE) -f docker-compose.local.yml up -d --build

# ----- Publishing -----

# docker login ghcr.io with env var TOKEN (GITHUB_TOKEN or GHCR_PAT)
login:
	@test -n "$$TOKEN" || (echo "$(ylw)Set TOKEN env var (GitHub token with 'write:packages')$(rst)"; exit 1)
	@echo "$$TOKEN" | $(DOCKER) login $(REGISTRY) -u $(OWNER) --password-stdin

publish: build
	@echo "$(grn)[push]$(rst) $(IMAGE):$(TAG)"
	$(DOCKER) push $(IMAGE):$(TAG)

publish-latest:
	@echo "$(grn)[tag+push]$(rst) $(IMAGE):$(LATEST)"
	$(DOCKER) tag $(IMAGE):$(TAG) $(IMAGE):$(LATEST)
	$(DOCKER) push $(IMAGE):$(LATEST)

# Create and select a buildx builder if not present
buildx:
	-$(DOCKER) buildx create --use --name f1builder >/dev/null 2>&1 || true
	$(DOCKER) buildx inspect --bootstrap >/dev/null

publish-multi: buildx
	@echo "$(grn)[buildx push]$(rst) $(PLATFORMS) -> $(IMAGE):$(TAG),$(LATEST)"
	$(DOCKER) buildx build \
		--platform $(PLATFORMS) \
		-t $(IMAGE):$(TAG) \
		-t $(IMAGE):$(LATEST) \
		--push .
