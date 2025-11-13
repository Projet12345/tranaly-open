# Tranaly - Makefile for development and deployment

.PHONY: help install dev-up dev-down build test lint clean deploy

# Default target
help: ## Show this help message
	@echo "Tranaly - Financial Intelligence Platform"
	@echo "Available commands:"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-20s\033[0m %s\n", $$1, $$2}'

# Development
install: ## Install all dependencies
	@echo "Installing dependencies..."
	@cd src/backend && pip install -r requirements.txt
	@cd src/frontend && npm install
	@cd src/ml-pipeline && pip install -r requirements.txt

dev-up: ## Start development environment
	@echo "Starting development environment..."
	@docker-compose up -d database redis
	@sleep 5
	@docker-compose up -d backend frontend ml-pipeline
	@echo "Services available at:"
	@echo "  Frontend: http://localhost:3000"
	@echo "  Backend API: http://localhost:8000"
	@echo "  API Docs: http://localhost:8000/docs"

dev-down: ## Stop development environment
	@echo "Stopping development environment..."
	@docker-compose down

dev-logs: ## Show logs from all services
	@docker-compose logs -f

dev-restart: ## Restart development environment
	@make dev-down
	@make dev-up

# Production
build: ## Build all Docker images
	@echo "Building Docker images..."
	@docker-compose build

deploy-staging: ## Deploy to staging environment
	@echo "Deploying to staging..."
	@docker-compose -f docker-compose.yml -f docker-compose.staging.yml up -d

deploy-prod: ## Deploy to production environment
	@echo "Deploying to production..."
	@docker-compose -f docker-compose.yml -f docker-compose.production.yml up -d

# Testing
test: ## Run all tests
	@echo "Running backend tests..."
	@cd src/backend && pytest tests/ -v
	@echo "Running frontend tests..."
	@cd src/frontend && npm run test
	@echo "Running ML pipeline tests..."
	@cd src/ml-pipeline && pytest tests/ -v

test-backend: ## Run backend tests only
	@cd src/backend && pytest tests/ -v

test-frontend: ## Run frontend tests only
	@cd src/frontend && npm run test

test-ml: ## Run ML pipeline tests only
	@cd src/ml-pipeline && pytest tests/ -v

test-e2e: ## Run end-to-end tests
	@cd tests && pytest e2e/ -v

test-coverage: ## Run tests with coverage report
	@cd src/backend && pytest tests/ --cov=app --cov-report=html
	@cd src/frontend && npm run test:coverage

# Code Quality
lint: ## Run linting for all components
	@echo "Linting backend..."
	@cd src/backend && black . && flake8 . && mypy .
	@echo "Linting frontend..."
	@cd src/frontend && npm run lint
	@echo "Linting ML pipeline..."
	@cd src/ml-pipeline && black . && flake8 .

lint-fix: ## Auto-fix linting issues
	@cd src/backend && black . && isort .
	@cd src/frontend && npm run lint:fix
	@cd src/ml-pipeline && black . && isort .

security-check: ## Run security checks
	@cd src/backend && bandit -r app/
	@cd src/frontend && npm audit
	@cd src/ml-pipeline && bandit -r app/

# Database
db-migrate: ## Run database migrations
	@cd src/backend && alembic upgrade head

db-rollback: ## Rollback last database migration
	@cd src/backend && alembic downgrade -1

db-reset: ## Reset database (WARNING: destroys all data)
	@docker-compose down -v
	@docker-compose up -d database
	@sleep 10
	@make db-migrate

db-seed: ## Seed database with sample data
	@cd src/backend && python scripts/seed_data.py

# ML Operations
ml-train: ## Train ML models
	@cd src/ml-pipeline && python scripts/train_models.py

ml-serve: ## Start ML model serving
	@docker-compose up -d ml-pipeline

ml-experiment: ## Run ML experiments
	@cd src/ml-pipeline && python scripts/run_experiments.py

# Monitoring
logs: ## Show application logs
	@docker-compose logs -f backend frontend ml-pipeline

metrics: ## Open monitoring dashboard
	@echo "Opening Grafana dashboard..."
	@open http://localhost:3001

health-check: ## Check service health
	@echo "Checking service health..."
	@curl -f http://localhost:8000/health || echo "Backend: DOWN"
	@curl -f http://localhost:3000 || echo "Frontend: DOWN"

# Utilities
clean: ## Clean up Docker resources
	@echo "Cleaning up..."
	@docker-compose down -v
	@docker system prune -f
	@docker volume prune -f

backup-db: ## Backup database
	@mkdir -p backups
	@docker exec tranaly_db pg_dump -U tranaly_user tranaly_db > backups/tranaly_$(shell date +%Y%m%d_%H%M%S).sql

restore-db: ## Restore database from backup (specify BACKUP_FILE)
	@docker exec -i tranaly_db psql -U tranaly_user -d tranaly_db < $(BACKUP_FILE)

shell-backend: ## Open shell in backend container
	@docker exec -it tranaly_backend bash

shell-frontend: ## Open shell in frontend container
	@docker exec -it tranaly_frontend sh

shell-db: ## Open PostgreSQL shell
	@docker exec -it tranaly_db psql -U tranaly_user -d tranaly_db

# Documentation
docs-serve: ## Serve documentation locally
	@cd docs && python -m http.server 8080

docs-build: ## Build documentation
	@cd docs && mkdocs build

# Git hooks
install-hooks: ## Install Git pre-commit hooks
	@pip install pre-commit
	@pre-commit install

# Environment setup
setup-env: ## Create environment files from templates
	@cp config/env.example src/backend/.env
	@cp config/env.example src/frontend/.env
	@echo "Environment files created. Please edit them with your settings."

init: ## Initialize project for development
	@make setup-env
	@make install
	@make install-hooks
	@make dev-up
	@make db-migrate
	@make db-seed
	@echo "Project initialized! Visit http://localhost:3000"

# Performance
benchmark: ## Run performance benchmarks
	@cd tests && python benchmarks/api_benchmark.py

load-test: ## Run load tests
	@cd tests && locust -f load_tests/locustfile.py --host http://localhost:8000

# Security
ssl-certs: ## Generate SSL certificates for local development
	@mkdir -p config/ssl
	@openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
		-keyout config/ssl/tranaly.key \
		-out config/ssl/tranaly.crt \
		-subj "/C=US/ST=State/L=City/O=Tranaly/CN=localhost"

# Kubernetes (for production)
k8s-deploy: ## Deploy to Kubernetes
	@kubectl apply -f deployment/k8s/

k8s-status: ## Check Kubernetes deployment status
	@kubectl get pods,services,ingress

k8s-logs: ## Get Kubernetes logs
	@kubectl logs -l app=tranaly -f

# Analytics
analytics: ## Generate analytics report
	@cd src/backend && python scripts/generate_analytics.py