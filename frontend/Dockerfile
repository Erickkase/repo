FROM amazonlinux:2023

# Actualizar paquetes e instalar Python 3
RUN yum -y update && yum -y install python3 && yum clean all

# Directorio de trabajo dentro del contenedor
WORKDIR /app

# Crear un archivo HTML simple con el mensaje
RUN echo 'Hola mundo desde linux 2025' > index.html

# Exponer el puerto 80 dentro del contenedor
EXPOSE 80

# Iniciar un servidor web simple en el puerto 80
CMD ["python3", "-m", "http.server", "80"]
