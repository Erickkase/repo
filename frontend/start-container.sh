#!/bin/bash
cd /opt/hola-mundo-aws-2025

# Construir la imagen
docker build -t hola-mundo-linux2025 .

# Eliminar contenedor anterior si existe
docker rm -f hola-mundo || true

# Levantar contenedor mapeando el puerto 80
docker run -d -p 80:80 --name hola-mundo --restart=always hola-mundo-linux2025
