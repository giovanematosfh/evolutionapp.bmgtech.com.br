#!/usr/bin/env bash
# Exporta a configuração da Evolution desta VPS, com senhas e chaves trocadas por CHANGE_ME,
# para ser versionada no GitHub. Não altera nada na VPS.
# Uso: sudo bash coletar-config.sh [dominio]
set -euo pipefail

DOMINIO=${1:-evolutionapp.bmgtech.com.br}
SAIDA=/root/evolution-config-export
rm -rf "$SAIDA"
mkdir -p "$SAIDA/docker" "$SAIDA/nginx"

# Troca valores sensíveis por CHANGE_ME (linhas CHAVE=valor e "CHAVE: valor"; e senhas dentro de URLs)
mascarar() {
  sed -E \
    -e 's#(://[^:/@[:space:]]+:)[^@[:space:]]+@#\1CHANGE_ME@#g' \
    -e 's#([?&](token|key|apikey|api_key|secret|password|senha|access_token)=)[^&[:space:]"'"'"']+#\1CHANGE_ME#Ig' \
    -e 's#(/webhooks?/evolution/)[^/?[:space:]"'"'"']+#\1CHANGE_ME#g' \
    -e 's#^([[:space:]-]*"?[A-Za-z0-9_.]*(KEY|SECRET|PASS|PASSWORD|TOKEN|SALT|PRIVATE|CREDENTIAL|_URI|DSN|AUTH)[A-Za-z0-9_.]*"?[[:space:]]*[=:][[:space:]]*).+$#\1CHANGE_ME#I'
}

echo "== Procurando a Evolution..."
INFO="$SAIDA/INSTALACAO.txt"
{
  echo "Coletado em: $(date '+%d/%m/%Y %H:%M')"
  echo "Domínio: $DOMINIO"
  echo "Sistema: $(. /etc/os-release && echo "$PRETTY_NAME")"
} > "$INFO"

DIR_COMPOSE=""
if command -v docker >/dev/null; then
  echo -e "\nContainers relacionados (nome | imagem | status):" >> "$INFO"
  docker ps -a --format '{{.Names}} | {{.Image}} | {{.Status}}' | grep -iE 'evolution|postgres|redis' >> "$INFO" || true
  C=$(docker ps -a --format '{{.Names}} {{.Image}}' | grep -iE 'evolution' | grep -viE 'postgres|redis' | head -1 | cut -d' ' -f1 || true)
  if [ -n "$C" ]; then
    DIR_COMPOSE=$(docker inspect "$C" --format '{{ index .Config.Labels "com.docker.compose.project.working_dir" }}' 2>/dev/null || true)
    echo -e "\nContainer principal: $C" >> "$INFO"
    echo "Pasta do docker compose: ${DIR_COMPOSE:-não é compose}" >> "$INFO"
    echo -e "\nVolumes do container:" >> "$INFO"
    docker inspect "$C" --format '{{range .Mounts}}{{.Type}} {{.Name}}{{.Source}} -> {{.Destination}}{{"\n"}}{{end}}' >> "$INFO" || true
    echo -e "\nPortas:" >> "$INFO"
    docker port "$C" >> "$INFO" 2>/dev/null || true
  fi
fi

if [ -n "$DIR_COMPOSE" ] && [ -d "$DIR_COMPOSE" ]; then
  for f in "$DIR_COMPOSE"/docker-compose*.y*ml "$DIR_COMPOSE"/compose*.y*ml; do
    [ -f "$f" ] && mascarar < "$f" > "$SAIDA/docker/$(basename "$f")"
  done
  for f in "$DIR_COMPOSE"/.env "$DIR_COMPOSE"/*.env; do
    [ -f "$f" ] && mascarar < "$f" > "$SAIDA/docker/$(basename "$f" | sed 's/^\.env$/env/').example"
  done
else
  echo -e "\nNão achei docker compose da Evolution. Serviços com 'evolution' no nome:" >> "$INFO"
  systemctl list-units --all --no-legend 2>/dev/null | grep -i evolution >> "$INFO" || true
  command -v pm2 >/dev/null && pm2 jlist 2>/dev/null | grep -o '"name":"[^"]*"' | grep -i evolution >> "$INFO" || true
fi

echo "== nginx..."
for f in $(grep -RlE "server_name[^;]*$DOMINIO" /etc/nginx/sites-enabled/ /etc/nginx/conf.d/ 2>/dev/null || true); do
  mascarar < "$(readlink -f "$f")" > "$SAIDA/nginx/$(basename "$f").conf"
done
[ -f /etc/nginx/conf.d/evolution-painel-auth.conf ] && cp /etc/nginx/conf.d/evolution-painel-auth.conf "$SAIDA/nginx/"

echo
echo "Pronto: $SAIDA"
find "$SAIDA" -type f | sed "s#$SAIDA/#  #"
echo
echo "Confira se não sobrou nenhuma senha:  grep -Rin 'senha_que_voce_conhece' $SAIDA"
