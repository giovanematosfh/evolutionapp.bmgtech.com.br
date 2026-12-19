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

## O que **nunca** vai para este repositório

- `.env` e qualquer senha, chave (`AUTHENTICATION_API_KEY`) ou connection string. A chave global controla **todos** os números dos clientes.
- Backups do banco e das sessões: quem tem esses arquivos consegue usar os números.

O `.gitignore` já barra esses arquivos. As configurações versionadas têm os valores sensíveis trocados por `CHANGE_ME`.

## Estrutura

```
docker/    docker compose e .env.example da instalação (gerados por scripts/coletar-config.sh)
nginx/     site do nginx do domínio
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
2. Copie `docker/` para a VPS, crie o `.env` a partir do `.env.example` preenchendo os `CHANGE_ME` (guarde as senhas fora do GitHub).
3. `docker compose up -d`
4. Copie `nginx/` para `/etc/nginx/sites-available/`, ative, gere o certificado (`certbot --nginx -d evolutionapp.bmgtech.com.br`).
5. `bash scripts/proteger-painel-evolution.sh`
6. Restaure o último backup (`scripts/backup-evolution.sh` gera) para não precisar ler o QR code de todos os números de novo.
7. Confira no ImpulseSend: Canais → Instâncias sem canal / status de cada canal.
