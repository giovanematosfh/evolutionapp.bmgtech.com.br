# evolutionapp.bmgtech.com.br

Instalação da **Evolution API** usada pelo ImpulseSend (WhatsApp não oficial) na VPS da hospedeaqui.

O código da Evolution **não** fica aqui: ele é o projeto oficial ([EvolutionAPI/evolution-api](https://github.com/EvolutionAPI/evolution-api)).
Aqui fica a **nossa instalação**: como ela sobe, o nginx, os scripts de manutenção e o roteiro para reinstalar.

| Item | Valor |
|---|---|
| Domínio | `evolutionapp.bmgtech.com.br` |
| Versão em uso | 2.3.7 |
| Quem usa | API do ImpulseSend (`Evolution:BaseUrl` / `Evolution:ApiKey` no appsettings da API) |
| Painel | `/manager`, protegido por senha no nginx (`scripts/proteger-painel-evolution.sh`) |
| Na VPS | `/opt/mensageria` (docker compose do projeto `mensageria`) |
| Junto no mesmo compose | Chatwoot v4.18 (`chat.bmgtech.com.br`), Postgres (pgvector 16) e Redis, compartilhados com a Evolution |
| Portas | Evolution `127.0.0.1:8080` e Chatwoot `127.0.0.1:3000`, só acessíveis pelo nginx |

## O que **nunca** vai para este repositório

- `.env` e qualquer senha, chave (`AUTHENTICATION_API_KEY`) ou connection string. A chave global controla **todos** os números dos clientes.
- Backups do banco e das sessões: quem tem esses arquivos consegue usar os números.

O `.gitignore` já barra esses arquivos. As configurações versionadas têm os valores sensíveis trocados por `CHANGE_ME`.

## Estrutura

```
INSTALACAO.txt  retrato da VPS na última coleta (containers, volumes, portas)
docker/    docker-compose.yml + .env.example, evolution.env.example, chatwoot.env.example
nginx/     mensageria.conf (sites chat. e evolutionapp.) + evolution-painel-auth.conf
scripts/   coletar-config.sh       exporta a configuração da VPS com segredos mascarados
           backup-evolution.sh     backup do banco e das sessões (fica na VPS, nunca no GitHub)
           proteger-painel-evolution.sh   senha no painel /manager sem afetar a API
```

## Atualizar este repositório com a configuração da VPS

```powershell
scp .\scripts\coletar-config.sh root@38.4.137.233:/root/
ssh root@38.4.137.233 "sed -i 's/\r$//' /root/coletar-config.sh && bash /root/coletar-config.sh"
scp -r root@38.4.137.233:/root/evolution-config-export .
```

Revise os arquivos de `evolution-config-export` (procure qualquer senha que sobrou), copie para `docker/` e `nginx/` e faça o commit.

## Reinstalar do zero (VPS nova)

1. Instale Docker e nginx.
2. Copie `docker/` para `/opt/mensageria`, crie `.env`, `evolution.env` e `chatwoot.env` a partir dos `.example` preenchendo os `CHANGE_ME` (guarde as senhas fora do GitHub). A pasta `init/` (scripts de criação dos bancos do Postgres) não está no git: recrie a partir do backup.
3. `cd /opt/mensageria && docker compose up -d`
   Para mudar o `evolution.env` depois: `docker compose up -d --no-deps --force-recreate evolution` (`restart` não relê o arquivo).
4. Copie `nginx/` para `/etc/nginx/sites-available/`, ative, gere o certificado (`certbot --nginx -d evolutionapp.bmgtech.com.br`).
5. `bash scripts/proteger-painel-evolution.sh`
6. Restaure o último backup (`scripts/backup-evolution.sh` gera) para não precisar ler o QR code de todos os números de novo.
7. Confira no ImpulseSend: Canais → Instâncias sem canal / status de cada canal.
