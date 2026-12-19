#!/usr/bin/env bash
# Coloca senha no painel da Evolution (página inicial e /manager) sem afetar a API usada pelo ImpulseSend.
# Uso: sudo bash proteger-painel-evolution.sh [dominio] [usuario]
set -euo pipefail

DOMINIO=${1:-evolutionapp.bmgtech.com.br}
USUARIO=${2:-admin}
DATA=$(date +%Y%m%d%H%M)
SENHAS=/etc/nginx/.htpasswd-evolution
MAPA=/etc/nginx/conf.d/evolution-painel-auth.conf
BACKUP_DIR=/root/nginx-backups

falha() { echo -e "\n[ERRO] $*" >&2; exit 1; }

command -v nginx >/dev/null || falha "nginx não encontrado."
command -v openssl >/dev/null || falha "openssl não encontrado."
grep -qE 'include\s+/etc/nginx/conf\.d/\*\.conf' /etc/nginx/nginx.conf \
  || falha "/etc/nginx/nginx.conf não inclui conf.d/*.conf; ajuste manual necessário."

# Arquivo do site da Evolution (o que tem o server_name do domínio)
ARQ=$(grep -RlE "server_name[^;]*[[:space:]]${DOMINIO//./\\.}([[:space:];]|$)" /etc/nginx/sites-enabled/ /etc/nginx/conf.d/ 2>/dev/null | head -1 || true)
[ -n "$ARQ" ] || falha "Não achei o site do nginx com server_name $DOMINIO."
ARQ=$(readlink -f "$ARQ")
if grep -q 'evolution_painel_auth' "$ARQ"; then
  echo "O painel já está protegido em $ARQ. Para trocar a senha, rode só:"
  echo "  printf '%s:%s\\n' $USUARIO \"\$(openssl passwd -apr1)\" > $SENHAS && systemctl reload nginx"
  exit 0
fi

echo "Site da Evolution : $ARQ"
echo "Protegido         : https://$DOMINIO/  e  https://$DOMINIO/manager"
echo "Continua livre    : todo o resto (API usada pelo ImpulseSend e webhooks)"
echo "Usuário           : $USUARIO"
read -r -p "Continuar? (s/N) " ok
[ "$ok" = "s" ] || [ "$ok" = "S" ] || falha "Cancelado, nada foi alterado."

read -r -s -p "Nova senha do painel: " SENHA; echo
read -r -s -p "Repita a senha: " SENHA2; echo
[ -n "$SENHA" ] && [ "$SENHA" = "$SENHA2" ] || falha "As senhas não conferem."

# Backup fora do sites-enabled (o nginx carregaria uma cópia lá dentro)
mkdir -p "$BACKUP_DIR"
cp -a "$ARQ" "$BACKUP_DIR/$(basename "$ARQ").bak-$DATA"

printf '%s:%s\n' "$USUARIO" "$(printf '%s' "$SENHA" | openssl passwd -apr1 -stdin)" > "$SENHAS"
unset SENHA SENHA2
chown root:www-data "$SENHAS" 2>/dev/null || true
chmod 640 "$SENHAS"

cat > "$MAPA" <<'NGX'
# Senha só no painel da Evolution; a API continua livre (ela já exige a apikey).
map $uri $evolution_painel_auth {
    default        off;
    "/"            "Painel restrito";
    ~^/manager     "Painel restrito";
}
NGX

# Liga a senha em cada bloco server desse domínio (logo após o server_name)
awk -v dom="$DOMINIO" -v senhas="$SENHAS" '
  { print }
  $0 ~ "server_name" && index($0, dom) {
    print "    auth_basic $evolution_painel_auth;"
    print "    auth_basic_user_file " senhas ";"
  }' "$BACKUP_DIR/$(basename "$ARQ").bak-$DATA" > "$ARQ"

if ! nginx -t 2>&1; then
  cp -a "$BACKUP_DIR/$(basename "$ARQ").bak-$DATA" "$ARQ"
  rm -f "$MAPA"
  falha "Configuração inválida; tudo foi restaurado. Nada mudou no ar."
fi
systemctl reload nginx

echo
echo "-> Conferindo..."
sleep 1
PAINEL=$(curl -s -o /dev/null -w '%{http_code}' "https://$DOMINIO/manager" || true)
API=$(curl -s -I "https://$DOMINIO/instance/fetchInstances" | grep -ci 'www-authenticate: basic' || true)
echo "Painel /manager sem senha: HTTP $PAINEL (esperado 401)"
[ "$API" = "0" ] && echo "API sem pedido de senha: OK" || echo "ATENÇÃO: a API está pedindo senha; restaure com: cp $BACKUP_DIR/$(basename "$ARQ").bak-$DATA $ARQ && rm $MAPA && systemctl reload nginx"
echo
echo "Pronto. Backup da configuração: $BACKUP_DIR/$(basename "$ARQ").bak-$DATA"
