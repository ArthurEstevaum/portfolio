# Deploy: GitHub Actions, GHCR, Coolify e Cloudflare

Fluxo: push na `main` -> job `test` -> job `image` (nix build + skopeo para o GHCR) -> job `deploy` (webhook do Coolify).
Em pull requests só roda o job `test`.

## 1. Repositório no GitHub e secrets

1. Crie o repositório `ArthurEstevaum/portfolio` (privado ou público) e faça o push:
   ```
   git remote add origin git@github.com:ArthurEstevaum/portfolio.git
   git push -u origin main
   ```
2. Em Settings > Secrets and variables > Actions, crie:
   - `COOLIFY_WEBHOOK`: URL do webhook de deploy do recurso no Coolify (ver passo 3).
   - `COOLIFY_TOKEN`: token de API do Coolify (Keys & Tokens > API tokens).
3. Em Settings > Actions > General, deixe "Workflow permissions" permitir que o `GITHUB_TOKEN` escreva pacotes (o workflow já declara `packages: write` no job `image`).

## 2. GHCR

- Depois do primeiro push, a imagem aparece em Packages (`ghcr.io/arthurestevaum/portfolio`).
- Pacote público: o Coolify baixa sem credencial.
- Pacote privado: no Coolify, em Keys & Tokens / Docker Registries, adicione o registry `ghcr.io` com seu usuário e um Personal Access Token com escopo `read:packages`.
- Se o pacote não estiver ligado ao repositório, vincule-o em Package settings > Connect repository.

## 3. Recurso "Docker Image" no Coolify

- **Sem domínio gerado pelo Coolify e sem porta mapeada no host** (veja o aviso na seção 4): remova o domínio sslip.io/Traefik e deixe "Ports Mappings" vazio.
- Image: `ghcr.io/arthurestevaum/portfolio`, tag `latest`.
- Porta exposta: `4000`.
- Volume persistente: destino `/data` (o container roda como uid 1000; o volume precisa ser gravável por esse uid).
- Variáveis de ambiente:
  | Variável | Exemplo |
  | --- | --- |
  | `SECRET_KEY_BASE` | saída de `mix phx.gen.secret` |
  | `PHX_HOST` | `estevao.beholder.app.br` (obrigatória; o app falha sem ela) |
  | `DATABASE_PATH` | `/data/portfolio.db` |
  | `PORT` | `4000` |
  | `BACKUP_DIR` | `/data/backups` (opcional) |
- Health check: método GET, caminho `/en`, porta 4000.
- Webhook: em Webhooks do recurso, copie a URL de deploy para o secret `COOLIFY_WEBHOOK`.
- Instância única: SQLite não suporta duas réplicas ao mesmo tempo; mantenha 1.

## 4. Cloudflare

> **AVISO: o container só pode ser alcançado pelo túnel da Cloudflare.** O app confia nos cabeçalhos `cf-connecting-ip`, `cf-ipcity` e `cf-ipcountry`. Se houver outro caminho até a porta 4000 (domínio gerado pelo Coolify como sslip.io/rota Traefik, ou mapeamento de porta no host), qualquer pessoa pode forjar esses cabeçalhos: burlar o limite diário de carimbos (IP falso) e escrever texto arbitrário na legenda dos carimbos (cidade/país). O app sanitiza cidade e país, mas o IP forjado não tem defesa.

- Zero Trust > Networks > Tunnels: adicione um Public Hostname (`estevao.beholder.app.br`) apontando para o serviço do container, `http://<container>:4000`.
- Rules > Transform Rules > Managed Transforms: ative "Add visitor location headers". Isso entrega `cf-ipcity` e `cf-ipcountry`; sem isso o carimbo mostra "algum lugar".
- Network > WebSockets: ligado (necessário para o LiveView).
- O app lê o IP do visitante em `cf-connecting-ip` (só para o limite diário, nunca gravado em disco).

## 5. Verificação

1. O workflow termina verde e a imagem aparece em Packages.
2. `https://estevao.beholder.app.br/pt` abre.
3. No console do navegador, o LiveView conecta uma vez e não reconecta em loop (aba Network > WS com status 101).
4. Ao carimbar o diário, o carimbo mostra a cidade real do visitante.
5. Rodando localmente (sem cabeçalhos da Cloudflare), a página funciona e o carimbo mostra "algum lugar". Em produção, confirme que `http://<ip-da-vps>:4000` NÃO responde.

## 6. Rollback

Cada build também publica a tag `ghcr.io/arthurestevaum/portfolio:<sha-do-commit>`.
Para voltar: no recurso do Coolify troque a tag de `latest` para o sha do commit bom e faça redeploy. Ou, por skopeo:
```
skopeo copy docker://ghcr.io/arthurestevaum/portfolio:<sha> docker://ghcr.io/arthurestevaum/portfolio:latest
```
e dispare o redeploy no Coolify. Depois conserte a `main` e volte a tag para `latest`.

## 7. Mudou o `mix.lock`?

O `flake.nix` usa `fetchMixDeps` com um hash fixo. Quando `mix.lock` mudar:
1. Troque o `hash` por `pkgs.lib.fakeHash` (ou `""`).
2. Rode `nix build .#image`; o erro mostra `got: sha256-...`.
3. Copie esse valor para o `hash` em `flake.nix` e rode o build de novo.
O `package-lock.json` (three) é lido por `importNpmLock` e não precisa de hash manual.
