$ErrorActionPreference = 'Stop'

Write-Host "[talentra] Starting clean PostgreSQL schema + 50K mock data load..." -ForegroundColor Cyan

# Ensure container is up and healthy
docker compose -f "C:\Users\vansh\OneDrive\Desktop\Talentra database\docker-compose.yml" up -d

Write-Host "[talentra] Waiting for talentra-postgres to be ready..."
do {
    Start-Sleep -Seconds 2
    $health = docker inspect -f "{{.State.Health.Status}}" talentra-postgres 2>$null
} while ($health -ne "healthy")

Write-Host "[talentra] Executing 50,000+ mock data generator..." -ForegroundColor Cyan
docker exec talentra-postgres psql -v ON_ERROR_STOP=1 -U talentra_admin -d talentra -f /opt/talentra/db/04_seed_mock/01_generate_50k_mock_data.sql

Write-Host "[talentra] Checking row totals across key tables..." -ForegroundColor Green
docker exec talentra-postgres psql -U talentra_admin -d talentra -c "
SELECT table_name, (xpath('/row/cnt/text()', query_to_xml(format('SELECT count(*) AS cnt FROM %I.%I', table_schema, table_name), false, true, '')))[1]::text::int AS row_count
FROM information_schema.tables
WHERE table_schema = 'public' AND table_type = 'BASE TABLE' AND table_name NOT LIKE 'part_%'
ORDER BY row_count DESC
LIMIT 25;"
