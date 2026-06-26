# Deploy na VPS (Docker + Postgres + HTTPS automático)

Sobe o backend em produção com HTTPS sem precisar comprar domínio
(usa `72-60-49-63.sslip.io`, que aponta pro IP `72.60.49.63`).

## Pré-requisitos
- VPS Ubuntu com acesso `ssh root@72.60.49.63`.
- Portas **80** e **443** abertas (firewall do provedor + `ufw` se ativo).

---

## 1. Copiar o backend pra VPS (rode no SEU PC, PowerShell)
```powershell
cd "c:\Users\Toddyzera\Documents\desenvolvendo jogo\idle-data-center-tycoon\backend"
ssh root@72.60.49.63 "mkdir -p /opt/carteira"
scp -r app requirements.txt Dockerfile docker-compose.yml Caddyfile .env.prod.example .dockerignore root@72.60.49.63:/opt/carteira/
```
(Copia só o necessário — sem `.venv` nem banco local.)

## 2. Na VPS — instalar Docker
```bash
ssh root@72.60.49.63
curl -fsSL https://get.docker.com | sh
```

## 3. Na VPS — configurar segredos
```bash
cd /opt/carteira
cp .env.prod.example .env
# Gera senhas fortes e joga no .env:
echo "POSTGRES_PASSWORD=$(openssl rand -hex 16)" >  .env
echo "SECRET_KEY=$(openssl rand -hex 32)"         >> .env
echo "PRIMEIRO_SAQUE_DELAY_HORAS=24"              >> .env
cat .env   # confira
```

## 4. Na VPS — subir tudo
```bash
docker compose up -d --build
docker compose ps          # os 3 servicos (db, api, caddy) devem ficar "Up"
```
Espere ~30s o Caddy emitir o certificado HTTPS.

## 5. Testar (de qualquer lugar)
```bash
curl https://72-60-49-63.sslip.io/
# esperado: {"ok":true,"service":"carteira","version":"0.1.0"}
```
Abra também no navegador:  https://72-60-49-63.sslip.io/docs

---

## 6. Apontar o app e o AdMob pro servidor
- Em [api.gd](../api.gd): `const BASE_URL := "https://72-60-49-63.sslip.io"`
- No AdMob (callback SSV do ad unit):
  `https://72-60-49-63.sslip.io/v1/tarefas/ssv/admob`

## Comandos úteis (VPS)
```bash
docker compose logs -f api     # ver logs da API
docker compose restart api     # reiniciar após mudar algo
docker compose down            # parar tudo (dados do Postgres ficam no volume)
docker compose up -d --build   # rebuild após atualizar o código (refazer passo 1)
```

## Quando tiver domínio próprio
Troque o hostname no [Caddyfile](Caddyfile) e no `BASE_URL`, aponte o DNS (registro
A) pro IP, e `docker compose restart caddy`. O HTTPS é reemitido sozinho.
