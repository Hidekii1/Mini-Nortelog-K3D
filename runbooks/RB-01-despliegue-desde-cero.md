# RB-01: Despliegue completo desde cero de mini-nortelog-k8s

## 1. Objetivo
Levantar desde cero el clúster local `mini-nortelog` en k3d, configurar las credenciales de base de datos, desplegar todos los servicios en el namespace `mini-nortelog` y verificar el acceso HTTP desde Windows y WSL2.

## 2. Requisitos previos
- **Docker Engine / Docker Desktop** en ejecución (con integración WSL2 activa).
- **k3d** (`v5.7.x` o superior).
- **kubectl** (`v1.31.x` o superior).
- **curl** y **make** instalados en Ubuntu (WSL2).
- Mínimo **3 GB de RAM libre** asignados a WSL2.

## 3. Procedimiento de despliegue

### Paso 1: Clonar el repositorio y preparar variables de entorno
```bash
git clone [https://github.com/](https://github.com/)<tu-usuario>/mini-nortelog-k8s.git
cd mini-nortelog-k8s
cp .env.example .env
