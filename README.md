# mini-nortelog-k8s

[![CI - Validar y Desplegar en k3d](https://github.com/<tu-usuario>/mini-nortelog-k8s/actions/workflows/ci.yml/badge.svg)](https://github.com/<tu-usuario>/mini-nortelog-k8s/actions/workflows/ci.yml)

Despliegue declarativo en Kubernetes (k3d/K3s) de la plataforma interna de **NorteLog**, una empresa ficticia de logística, con web corporativa, microservicio de seguimiento de envíos, PostgreSQL persistente, Adminer e Ingress con Traefik.

> **English summary:** `mini-nortelog-k8s` is a reproducible local Kubernetes portfolio project built with k3d and K3s on WSL2. It deploys a multi-tier logistics platform (Nginx, whoami, PostgreSQL with persistent storage, Adminer, and Traefik Ingress) using Kustomize, Makefile automation, and full end-to-end GitHub Actions CI.

---

## 2. Arquitectura

### Nivel 1: Exterior (Windows, WSL2 y contenedores k3d)

```text
+-----------------------------------------------------------------------+
| Windows 11 (Navegador Web)                                            |
|  - [http://web.nortelog.localhost:8080](http://web.nortelog.localhost:8080)                                 |
|  - [http://envios.nortelog.localhost:8080](http://envios.nortelog.localhost:8080)                              |
|  - [http://adminer.nortelog.localhost:8080](http://adminer.nortelog.localhost:8080)                             |
+-----------------------------------+-----------------------------------+
                                    | Reenvío automático localhost:8080
+-----------------------------------v-----------------------------------+
| WSL2 (Ubuntu) - Docker Engine                                         |
|  +-----------------------------------------------------------------+  |
|  | k3d-mini-nortelog-serverlb (Proxy TCP: 8080 -> 80)              |  |
|  +-------+------------------------+------------------------+-------+  |
|          |                        |                        |          |
|  +-------v--------+       +-------v--------+       +-------v--------+ |
|  | server-0 (K3s) |       | agent-0 (K3s)  |       | agent-1 (K3s)  | |
|  | Control Plane  |       | Worker Node    |       | Worker Node    | |
|  +----------------+       +----------------+       +----------------+ |
+-----------------------------------------------------------------------+
```

## Nivel 2: Interior del clúster (Namespace mini-nortelog)

```Plaintext
                       [ Traefik Ingress Controller ]
                                     |
       +-----------------------------+-----------------------------+
       | Host: web...                | Host: envios...             | Host: adminer...
+------v-------+              +------v-------+              +------v-------+
| Service: web |              | Service:     |              | Service:     |
| ClusterIP:80 |              | envios :80   |              | adminer :80  |
+------+-------+              +------+-------+              +------+-------+
       |                             |                             |
+------v-------+              +------v-------+              +------v-------+
| Deployment   |              | Deployment   |              | Deployment   |
| web (2 reps) |              | envios (3 r) |              | adminer (1r) |
+------+-------+              +--------------+              +------+-------+
       |                                                           | DNS: postgres:5432
+------v-------+                                            +------v-------+
| ConfigMap    |                                            | Service:     |
| web-html     |                                            | postgres     |
+--------------+                                            +------+-------+
                                                                   |
                                                            +------v-------+
                                                            | Deployment   |
                                                            | postgres (1) |
                                                            +--+--------+--+
                                                               |        |
                                                +--------------v+      +v-------------+
                                                | Secret        |      | PVC (1Gi)    |
                                                | postgres-     |      | local-path   |
                                                | secret        |      | postgres-pvc |
                                                +---------------+      +--------------+
```

# 3. Tecnologías

Tecnología Versión Función en el proyecto
k3d v5.7.5 Orquestación de nodos K3s dentro de contenedores Docker en local y CI.
K3s v1.31.4-k3s1 Distribución ligera de Kubernetes con Traefik y local-path integrados.
Kustomize Integrado en kubectl Gestión declarativa y agrupación de manifiestos en k8s/.
Traefik Integrado en K3s Ingress Controller que enruta por nombre de host (\*.nortelog.localhost).
Nginx 1.27.3-alpine Servidor web que sirve el portal corporativo desde un ConfigMap.
traefik/whoami v1.10.3 Simulador de microservicio de envíos que identifica el Pod que responde.
PostgreSQL 16.6-alpine Base de datos relacional con almacenamiento persistente (PVC de 1 GiB).
Adminer 4.8.1 Interfaz web ligera para administrar PostgreSQL conectada por Service DNS.
GitHub Actions ubuntu-latest Pipeline CI con validación (yamllint, kubeconform, gitleaks) y despliegue real en k3d.

# 4. Requisitos previos

Probado en Windows 11 con WSL2 (Ubuntu 24.04 LTS) con al menos 3 GB de RAM disponibles para WSL2 y 5 GB de espacio libre en disco:

Docker Engine / Docker Desktop: v27.x o superior

k3d: v5.7.5

kubectl: v1.31.4

GNU Make y curl

# 5. Cómo levantarlo

```Bash
git clone [https://github.com/](https://github.com/)<tu-usuario>/mini-nortelog-k8s.git
cd mini-nortelog-k8s
cp .env.example .env
make cluster secret deploy test
```

Una vez finalizado, abre en tu navegador de Windows:

- Web corporativa: http://web.nortelog.localhost:8080

- Seguimiento de envíos: http://envios.nortelog.localhost:8080

- Administración BD (Adminer): http://adminer.nortelog.localhost:8080

# 6. Pruebas realizadas

Se han validado 7 escenarios operativos documentados con comandos y salidas reales en docs/pruebas.md:

Autorreparación: Eliminación de un Pod de web y recreación automática por su Deployment.

Reparto de carga: Balanceo de peticiones HTTP entre los 3 Pods de envios.

Escalado: Escalado dinámico de envios de 3 a 5 réplicas y reducción a 2.

Rolling Update y Rollback: Cambio de versión de envios, seguimiento con rollout status y reversión con rollout undo.

Caída de nodo: Parada de k3d-mini-nortelog-agent-1, continuidad de servicios redundantes y reprogramación automática de Pods.

Persistencia en tres niveles: Comprobación de supervivencia de datos en PostgreSQL tras borrar el Pod (sobrevive), reiniciar el clúster con stop/start (sobrevive) y destruirlo con destroy (se pierde al eliminarse el contenedor Docker que aloja el volumen local-path).

Reconstrucción total: Levantamiento completo desde cero en menos de 90 segundos.

# 7. Limitaciones

Este entorno está diseñado para aprendizaje y portafolio local, no para producción, debido a:

Clúster single-host en contenedores (k3d): Todos los nodos comparten el kernel de WSL2; un fallo del host detiene todo el clúster.

Almacenamiento local sin replicación (local-path): Los datos de PostgreSQL residen dentro del contenedor de un único agente; si ese nodo falla definitivamente, los datos no están replicados en otros nodos.

Base de datos sin alta disponibilidad: PostgreSQL corre con 1 sola réplica y estrategia Recreate, generando un breve corte durante reinicios.

Control Plane único y sin TLS: Solo existe 1 nodo server y el tráfico circula por HTTP en el puerto 8080 sin certificados TLS ni políticas de red (NetworkPolicies).

> [!NOTE]
> Proyecto formativo desarrollado con fines educativos utilizando NorteLog, una empresa ficticia.
