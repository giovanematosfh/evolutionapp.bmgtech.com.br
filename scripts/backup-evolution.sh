#!/usr/bin/env bash
# Backup da Evolution na própria VPS (banco e sessões dos números). NÃO vai para o GitHub:
# contém as sessões do WhatsApp; quem tiver o arquivo pode usar os números.
# Uso: sudo bash backup-evolution.sh        (agendar: crontab -e  ->  0 3 * * * bash /root/backup-evolution.sh)
set -euo pipefail

DESTINO=/var/www/backups/evolution
DATA=$(date +%Y%m%d%H%M)
MANTER_DIAS=14
mkdir -p "$DESTINO"
chmod 700 "$DESTINO"

C=$(docker ps --format '{{.Names}} {{.Image}}' | grep -i evolution | grep -viE 'postgres|redis' | head -1 | cut -d' ' -f1 || true)
[ -n "$C" ] || { echo "Container da Evolution não encontrado."; exit 1; }

# Banco da Evolution (container postgres do mesmo compose, se houver)
# Só o postgres do MESMO compose da Evolution (na VPS há também o banco do n8n)
PROJETO=$(docker inspect "$C" --format '{{ index .Config.Labels "com.docker.compose.project" }}' 2>/dev/null || true)
PG=$(docker ps --filter "label=com.docker.compose.project=$PROJETO" --format '{{.Names}} {{.Image}}' | grep -iE 'postgres|pgvector' | head -1 | cut -d' ' -f1 || true)
if [ -n "$PG" ]; then
  echo "-> Banco ($PG)..."
  docker exec "$PG" sh -c 'pg_dumpall -U "${POSTGRES_USER:-postgres}"' | gzip > "$DESTINO/evolution-db-$DATA.sql.gz"
fi

# Volumes da Evolution (sessões/instâncias)
for V in $(docker inspect "$C" --format '{{range .Mounts}}{{if eq .Type "volume"}}{{.Name}} {{end}}{{end}}'); do
  echo "-> Volume $V..."
  docker run --rm -v "$V":/dados -v "$DESTINO":/backup alpine tar -czf "/backup/evolution-vol-$V-$DATA.tar.gz" -C /dados .
done

find "$DESTINO" -type f -mtime +"$MANTER_DIAS" -delete
echo "Backup em $DESTINO (mantém $MANTER_DIAS dias):"
ls -lh "$DESTINO" | tail -5
