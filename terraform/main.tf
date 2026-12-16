terraform {
  required_version = ">= 1.9.0"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

provider "docker" {}

locals {
  app_env = [
    for line in split("\n", file("${path.module}/../.env")) :
    trimspace(line)
    if can(regex("^[A-Za-z_][A-Za-z0-9_]*=", trimspace(line)))
  ]
}

resource "docker_network" "app" {
  name   = "taskflow-tf-net"
  driver = "bridge"
}

resource "docker_image" "postgres" {
  name         = "postgres:16-alpine"
  keep_locally = true
}

resource "docker_image" "redis" {
  name         = "redis:7-alpine"
  keep_locally = true
}

resource "docker_image" "backend" {
  name         = "localhost:5000/ssed-backend:1.0.0"
  keep_locally = true
}

resource "docker_image" "frontend" {
  name         = "localhost:5000/ssed-frontend:1.0.0"
  keep_locally = true
}

resource "docker_container" "postgres" {
  name  = "tf-postgres"
  image = docker_image.postgres.image_id
  env   = local.app_env

  networks_advanced {
    name    = docker_network.app.name
    aliases = ["postgres"]
  }

  volumes {
    host_path      = abspath("${path.module}/../backend/db/init.sql")
    container_path = "/docker-entrypoint-initdb.d/init.sql"
    read_only      = true
  }
}

resource "docker_container" "redis" {
  name  = "tf-redis"
  image = docker_image.redis.image_id

  networks_advanced {
    name    = docker_network.app.name
    aliases = ["redis"]
  }
}

resource "docker_container" "backend" {
  name  = "tf-backend"
  image = docker_image.backend.image_id
  env   = local.app_env

  networks_advanced {
    name    = docker_network.app.name
    aliases = ["backend"]
  }

  depends_on = [
    docker_container.postgres,
    docker_container.redis
  ]
}

resource "docker_container" "frontend" {
  name  = "tf-frontend"
  image = docker_image.frontend.image_id

  networks_advanced {
    name = docker_network.app.name
  }

  ports {
    internal = 80
    external = 8082
    ip       = "127.0.0.1"
  }

  labels {
    label = "environment"
    value = "production"
  }

  depends_on = [docker_container.backend]
}

output "app_url" {
  value = "http://localhost:8082"
}
