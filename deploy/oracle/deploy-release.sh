#!/usr/bin/env bash
# Executado na VM; nunca altera volumes ou reinicia banco, Redis ou Caddy.
set -Eeuo pipefail
umask 077

sha=${1:?Informe o SHA da release}
[[ "$sha" =~ ^[0-9a-f]{40}$ ]]
api="lojinha-api-oracle:$sha"
web="lojinha-web-oracle:$sha"
docker image inspect "$api" "$web" >/dev/null
label() { docker inspect --format "{{index .Config.Labels \"$2\"}}" "$1"; }
project=$(label lojinha-api com.docker.compose.project)
compose=$(label lojinha-api com.docker.compose.project.config_files)
[[ -n "$project" && "$compose" = /* && "$compose" != *,* && -f "$compose" ]]
[[ "$(label lojinha-web com.docker.compose.project)" == "$project" ]]
[[ "$(label lojinha-web com.docker.compose.project.config_files)" == "$compose" ]]
workdir=$(label lojinha-api com.docker.compose.project.working_dir)
[[ "$workdir" = /* && -d "$workdir" ]]
dc=(docker compose -p "$project" --project-directory "$workdir" -f "$compose")
"${dc[@]}" config --quiet
for service in lojinha-api lojinha-web lojinha-postgres lojinha-redis; do
  [[ "$(docker inspect -f '{{.State.Running}}' "$service")" == true ]]
done
backupdir="$HOME/lojinha-deploy-backups"
mkdir -p "$backupdir"
chmod 700 "$backupdir"
exec 9>"$backupdir/.lock"
flock -n 9
snapshot=$(mktemp -d "$backupdir/$(date +%Y%m%d-%H%M%S)-${sha:0:12}-XXXXXX")
cp -p "$compose" "$snapshot/docker-compose.yml"
chmod 600 "$snapshot/docker-compose.yml"
# Backup local, nao versionado, antes da inicializacao de uma nova API.
docker exec lojinha-postgres pg_dump -U lojinha -d lojinha -Fc > "$snapshot/database.dump"
docker exec -i lojinha-postgres pg_restore --list < "$snapshot/database.dump" >/dev/null

# Substitui exclusivamente as duas referencias de imagem na configuracao viva.
# Falha se a configuracao real nao corresponder ao padrao conhecido.
python3 - "$compose" "$api" "$web" <<'PY'
import os, pathlib, re, stat, sys, tempfile
p=pathlib.Path(sys.argv[1])
text=p.read_text()
for service, target in zip(('api','web'), sys.argv[2:]):
    rx=rf'(?m)^(\s*image:\s*)lojinha-{service}-oracle:[^\s#]+(\s*)$'
    text,count=re.subn(rx,lambda m:m[1]+target+m[2],text)
    if count!=1:
        raise SystemExit(f'Referencia de imagem inesperada: {service}')
# Preserva as permissoes do arquivo existente.
# Escreve primeiro em arquivo temporario no mesmo filesystem.
fd, temp = tempfile.mkstemp(dir=p.parent)
try:
    with os.fdopen(fd, "w") as handle:
        handle.write(text)
    os.chmod(temp, stat.S_IMODE(p.stat().st_mode))
    os.replace(temp, p)
finally:
    if os.path.exists(temp):
        os.unlink(temp)
PY
restore() {
  status=$?
  trap - ERR
  echo "Falha no deploy. Tentando restaurar as imagens anteriores."
  cp "$snapshot/docker-compose.yml" "$compose"
  "${dc[@]}" up -d --no-deps --no-build --pull never --wait --wait-timeout 180 api web || true
  echo "Banco nao restaurado automaticamente; verificar compatibilidade de migrations."
  exit "$status"
}
trap restore ERR
"${dc[@]}" config --quiet
"${dc[@]}" up -d --no-deps --no-build --pull never --wait --wait-timeout 180 api web
docker exec lojinha-api curl --fail --silent --show-error http://127.0.0.1:8080/health >/dev/null
docker exec lojinha-web wget -q --spider http://127.0.0.1
trap - ERR
echo "Release $sha publicada. Backup local: $snapshot"
