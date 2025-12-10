#!/bin/bash
yum update -y
yum install -y docker
systemctl enable docker
systemctl start docker

docker rm -f backend-app || true

docker pull erickkase/hola-mundo-aws-backend-2025:latest
docker run -d --name backend-app -p 80:80 erickkase/hola-mundo-aws-backend-2025:latest
