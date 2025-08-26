# 🚀 Spring Boot REST API + Terraform + AWS CI/CD

This project demonstrates how to build, containerize, and deploy a **Spring Boot REST API** into AWS using **Terraform** for infrastructure-as-code and **GitHub Actions** for CI/CD.

---

## 📌 Features

- **Spring Boot REST API**
  - Java 21, Gradle
  - CRUD `Todo` endpoint
  - PostgreSQL via Spring Data JPA
  - Database migrations with Flyway
  - Actuator endpoints (`/actuator/health`, `/actuator/prometheus`)

- **Infrastructure (Terraform)**
  - VPC with public/private subnets
  - Application Load Balancer (ALB)
  - EC2 instance (running Dockerized API)
  - Amazon RDS (PostgreSQL)
  - AWS SSM Parameter Store for DB credentials
  - ECR (Elastic Container Registry) for Docker images

- **CI/CD (GitHub Actions)**
  - On `git push main`:
    1. Build & test Spring Boot app
    2. Build & push Docker image to ECR
    3. Run `terraform apply` to deploy infrastructure
  - Outputs ALB DNS for live testing

---

## 🏗️ Architecture

```mermaid
flowchart TD
    subgraph AWS[VPC]
        ALB[Application Load Balancer]
        EC2[EC2 Instance - Docker]
        RDS[(Postgres DB)]
    end

    Dev[Developer Push to GitHub] -->|CI/CD| GitHub[GitHub Actions]
    GitHub -->|Docker Build & Push| ECR[ECR Repo]
    GitHub -->|Terraform Apply| AWS

    ALB -->|HTTP 80| EC2
    EC2 -->|JDBC| RDS
## 🏗️ Architecture

![AWS Architecture](docs/springboot-aws-architecture.png)
