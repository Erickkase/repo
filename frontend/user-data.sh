#!/bin/bash
yum update -y

# Instalar Docker
amazon-linux-extras install docker -y
systemctl enable docker
systemctl start docker

# Por si ya existía algo en el puerto 80
docker stop hola-mundo-aws || true
docker rm hola-mundo-aws || true

# Ejecutar tu imagen de Docker Hub
docker run -d -p 80:80 --name hola-mundo-aws \
  erickkase/hola-mundo-aws-2025:latest
