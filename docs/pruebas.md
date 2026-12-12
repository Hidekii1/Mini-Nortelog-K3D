# Evidencias y Pruebas de Funcionamiento

Todas las pruebas se han ejecutado sobre el clúster `mini-nortelog` en WSL2 (Ubuntu) con el namespace `mini-nortelog`.

---

## Prueba 1: Autorreparación (Self-healing)

**Objetivo:** Verificar que al eliminar manualmente un Pod de `web`, el `Deployment` detecta la desviación respecto a `replicas: 2` y crea uno nuevo automáticamente.

**Comandos ejecutados:**

```bash
kubectl get pods -n mini-nortelog -l app=web
kubectl delete pod -n mini-nortelog <nombre-pod-web>
kubectl get pods -n mini-nortelog -l app=web
```

**Salida obtenida:**

![Prueba1](./img/Captura%20de%20pantalla%202026-12-12%20191245.png)

![Prueba2](./img/Captura%20de%20pantalla%202026-12-12%20191254.png)

![Prueba3](./img/Captura%20de%20pantalla%202026-12-12%20191304.png)

**Conclusión:** El controlador ReplicaSet asociado al Deployment web restableció las 2 réplicas en pocos segundos sin intervención manual.

## Prueba 2: Reparto de carga (Load Balancing)

**Objetivo:** Comprobar que el Service envios distribuye las peticiones HTTP entre las 3 réplicas de traefik/whoami.

**Comandos ejecutados:**

```bash
for i in {1..9}; do
  curl -s -H "Host: envios.nortelog.localhost" http://localhost:8080 | grep "Hostname:"
done
```

**Salida obtenida:**

![Prueba4](./img/Captura%20de%20pantalla%202026-12-12%20192232.png)

**Conclusión:** kube-proxy / Traefik reparte el tráfico entre los 3 endpoints activos del servicio envios.

## Prueba 3: Escalado horizontal dinámico

**Objetivo:** Escalar envios de 3 a 5 réplicas y reducirlo posteriormente a 2 réplicas.

**Comandos ejecutados:**

```bash
kubectl scale deployment/envios -n mini-nortelog --replicas=5
kubectl rollout status deployment/envios -n mini-nortelog
kubectl get pods -n mini-nortelog -l app=envios

kubectl scale deployment/envios -n mini-nortelog --replicas=2
kubectl rollout status deployment/envios -n mini-nortelog
kubectl get pods -n mini-nortelog -l app=envios
```

**Salida obtenida:**

![Prueba6](./img/Captura%20de%20pantalla%202026-12-12%20201119.png)

![Prueba7](./img/Captura%20de%20pantalla%202026-12-12%20201247.png)

**Conclusión:** El escalado declarativo ajusta el número de réplicas sin interrupción del servicio.

## Prueba 4: Actualización progresiva (Rolling Update) y vuelta atrás (Rollback)

**Objetivo:** Actualizar la imagen de envios a traefik/whoami:v1.10.2, supervisar el despliegue y revertirlo con rollout undo.

**Comandos ejecutados:**

```bash
kubectl set image deployment/envios whoami=traefik/whoami:v1.10.2 -n mini-nortelog
kubectl rollout status deployment/envios -n mini-nortelog
kubectl describe deployment/envios -n mini-nortelog | grep Image:

kubectl rollout undo deployment/envios -n mini-nortelog
kubectl rollout status deployment/envios -n mini-nortelog
kubectl describe deployment/envios -n mini-nortelog | grep Image:
```

**Salida obtenida:**

![Prueba8](./img/Captura%20de%20pantalla%202026-12-12%20202204.png)

![Prueba9](./img/Captura%20de%20pantalla%202026-12-12%20202544.png)

**Conclusión:** Kubernetes aplica actualizaciones sin tiempo de inactividad y permite revertir instantáneamente a la revisión anterior.

## Prueba 5: Caída y recuperación de un nodo agent

**Objetivo:** Detener el contenedor Docker k3d-mini-nortelog-agent-1 y observar el comportamiento de los servicios y la reprogramación de Pods.

**Comandos ejecutados:**

```bash
kubectl get pods -n mini-nortelog -o wide
k3d node stop k3d-mini-nortelog-agent-1
kubectl get nodes
kubectl get pods -n mini-nortelog -o wide -w

# Tras observar la recuperación:

k3d node start k3d-mini-nortelog-agent-1
kubectl get nodes
```

**Salida obtenida:**

![Prueba10](./img/Captura%20de%20pantalla%202026-12-12%20202831.png)

![Prueba11](./img/Captura%20de%20pantalla%202026-12-12%20202916.png)

**Análisis del comportamiento:**

- **Qué sigue respondiendo al instante:** Los servicios con réplicas distribuidas en server-0 y agent-0 (web, envios) siguen respondiendo sin corte porque Traefik y el Service enrutan únicamente a los endpoints Ready.

- **Qué tarda en recuperarse:** Cuando K3s detecta que agent-1 deja de enviar heartbeats (node-monitor-grace-period, ~40 segundos) y supera el pod-eviction-timeout, marca los Pods de ese nodo como Terminating y crea reemplazos en los nodos sanos (server-0 o agent-0). Si PostgreSQL estaba en agent-1, tarda ese intervalo más el arranque del contenedor (~45-60 s en total).

## Prueba 6: Persistencia en tres niveles

**Preparación de datos iniciales:**
Nos conectamos a PostgreSQL (o mediante Adminer en http://adminer.nortelog.localhost:8080) y creamos la tabla envios con 3 filas:

```bash
POD_PG=$(kubectl get pod -n mini-nortelog -l app=postgres -o jsonpath='{.items[0].metadata.name}')
kubectl exec -it -n mini-nortelog "$POD_PG" -- psql -U nortelog_admin -d nortelog -c "
CREATE TABLE envios (id SERIAL PRIMARY KEY, codigo VARCHAR(20), destino VARCHAR(50));
INSERT INTO envios (codigo, destino) VALUES
('NL-1001', 'Bilbao'),
('NL-1002', 'Santander'),
('NL-1003', 'Oviedo');
SELECT * FROM envios;
"
```

![](./img/Captura%20de%20pantalla%202026-12-12%20204544.png)

### Nivel 6a: Borrar el Pod de PostgreSQL

```bash
kubectl delete pod -n mini-nortelog -l app=postgres
kubectl rollout status deployment/postgres -n mini-nortelog
POD_PG=$(kubectl get pod -n mini-nortelog -l app=postgres -o jsonpath='{.items[0].metadata.name}')
kubectl exec -it -n mini-nortelog "$POD_PG" -- psql -U nortelog_admin -d nortelog -c "SELECT * FROM envios;"
```

**Resultado:** Los datos sobreviven (las 3 filas siguen presentes).

![](./img/Captura%20de%20pantalla%202026-12-12%20205040.png)

**Explicación:** Al borrar solo el Pod, el PersistentVolumeClaim (postgres-pvc) y su PersistentVolume asociado permanecen intactos. El nuevo Pod vuelve a montar el mismo volumen en /var/lib/postgresql/data y PostgreSQL lee los ficheros de /var/lib/postgresql/data/pgdata sin reinicializar la base de datos.

### Nivel 6b: Parar y arrancar el clúster (make stop y make start)

```bash
make stop
make start
kubectl rollout status deployment/postgres -n mini-nortelog
POD_PG=$(kubectl get pod -n mini-nortelog -l app=postgres -o jsonpath='{.items[0].metadata.name}')
kubectl exec -it -n mini-nortelog "$POD_PG" -- psql -U nortelog_admin -d nortelog -c "SELECT \* FROM envios;"
```

**Resultado:** Los datos sobreviven.

![](./img/Captura%20de%20pantalla%202026-12-12%20205343.png)

**Explicación:** k3d cluster stop ejecuta docker stop sobre los contenedores que simulan los nodos (k3d-mini-nortelog-server-0, agent-0, agent-1), deteniendo los procesos pero conservando la capa escribible y los volúmenes de Docker en el disco de WSL2. Al ejecutar make start, los contenedores se reanudan exactamente en el mismo estado.

### Nivel 6c: Destruir y recrear el clúster (make destroy y make cluster secret deploy)

```bash
make destroy
make cluster secret deploy
POD_PG=$(kubectl get pod -n mini-nortelog -l app=postgres -o jsonpath='{.items[0].metadata.name}')
kubectl exec -it -n mini-nortelog "$POD_PG" -- psql -U nortelog_admin -d nortelog -c "SELECT \* FROM envios;"
```

- **Resultado:** Los datos se pierden (`ERROR: relation "envios" does not exist`).

![](./img/Captura%20de%20pantalla%202026-12-12%20205507.png)

![](./img/Captura%20de%20pantalla%202026-12-12%20205610.png)

- **Explicación técnica (¿dónde guarda los datos `local-path`?):** La StorageClass `local-path` de K3s crea un volumen de tipo `hostPath` dentro de `/var/lib/rancher/k3s/storage/pvc-<uuid>\_mini-nortelog_postgres-pvc` en el sistema de ficheros interno del contenedor Docker que actúa como nodo de k3d. Cuando se ejecuta k3d cluster delete, k3d elimina por completo los contenedores de los nodos y sus volúmenes Docker asociados (docker rm -v). Al levantar un clúster nuevo, se crea un contenedor limpio y se aprovisiona un PVC nuevo desde cero.

## Prueba 7: Reconstrucción total cronometrada

**Objetivo:** Medir el tiempo total desde un entorno inexistente hasta tener los 3 endpoints operativos.

**Comando ejecutado:**

```bash
make destroy
time (make cluster secret deploy test)
```

**Salida obtenida:**

![](./img/Captura%20de%20pantalla%202026-12-12%20205851.png)

![](./img/Captura%20de%20pantalla%202026-12-12%20205953.png)
