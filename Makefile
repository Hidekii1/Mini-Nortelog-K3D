CLUSTER_NAME := mini-nortelog
NAMESPACE := mini-nortelog
CONFIG_FILE := k3d/cluster.yaml
ENV_FILE := .env

IMAGES := \
	nginx:1.27.3-alpine \
	traefik/whoami:v1.10.3 \
	postgres:16.6-alpine \
	adminer:4.8.1

.PHONY: cluster secret deploy test images stop start destroy

cluster:
	k3d cluster create --config $(CONFIG_FILE)

secret:
	@if [ ! -f $(ENV_FILE) ]; then echo "Error: falta $(ENV_FILE). Ejecuta: cp .env.example .env"; exit 1; fi
	kubectl create namespace $(NAMESPACE) --dry-run=client -o yaml | kubectl apply -f -
	kubectl create secret generic postgres-secret \
		--namespace $(NAMESPACE) \
		--from-env-file=$(ENV_FILE) \
		--dry-run=client -o yaml | kubectl apply -f -

deploy:
	kubectl apply -k k8s/
	kubectl rollout status deployment/web -n $(NAMESPACE) --timeout=120s
	kubectl rollout status deployment/envios -n $(NAMESPACE) --timeout=120s
	kubectl rollout status deployment/postgres -n $(NAMESPACE) --timeout=120s
	kubectl rollout status deployment/adminer -n $(NAMESPACE) --timeout=120s

test:
	@echo "Comprobando web.nortelog.localhost..."
	@curl -fsS -H "Host: web.nortelog.localhost" http://localhost:8080 | grep "NorteLog" > /dev/null && echo "OK: Web responde"
	@echo "Comprobando envios.nortelog.localhost..."
	@curl -fsS -H "Host: envios.nortelog.localhost" http://localhost:8080 | grep "Hostname:" > /dev/null && echo "OK: Envíos responde"
	@echo "Comprobando adminer.nortelog.localhost..."
	@curl -fsS -H "Host: adminer.nortelog.localhost" http://localhost:8080 | grep "Adminer" > /dev/null && echo "OK: Adminer responde"

images:
	@for img in $(IMAGES); do \ 	docker pull $$img; \
	done
	k3d image import $(IMAGES) -c$(CLUSTER_NAME)

stop:
	k3d cluster stop $(CLUSTER_NAME)

start:
	k3d cluster start $(CLUSTER_NAME)

destroy:
	k3d cluster delete $(CLUSTER_NAME)
