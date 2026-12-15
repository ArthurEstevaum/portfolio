# Deploy: GitHub Actions, GHCR, Coolify e Cloudflare

Fluxo: push na `main` -> job `test` -> job `image` (nix build + skopeo para o GHCR) -> job `deploy` (webhook do Coolify).
Em pull requests só roda o job `test`.

## 1. Repositório no GitHub e secrets

1. O repositório público `ArthurEstevaum/portfolio` já existe, com `main` e a branch de trabalho enviadas.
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

- Crie o recurso no mesmo servidor do tunnel (o `cloudflared` roda como container no projeto Beholder ERP).
- Domínio: `https://estevao.beholder.app.br`. Apague o domínio sslip.io que o Coolify gera sozinho.
- "Ports Mappings" vazio: o Traefik do Coolify encaminha para a porta 4000 do container pela rede Docker; nada é publicado no host.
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
  | `LISTENBRAINZ_USER` | `ArthurEstevaum` (opcional; liga a música ao vivo na seção Agora) |
- Health check: método GET, caminho `/en`, porta 4000.
- Webhook: em Webhooks do recurso, copie a URL de deploy para o secret `COOLIFY_WEBHOOK`.
- Instância única: SQLite não suporta duas réplicas ao mesmo tempo; mantenha 1.

## 4. Cloudflare

> **AVISO: o site só pode ser alcançado pelo túnel da Cloudflare.** O app confia nos cabeçalhos `cf-connecting-ip`, `cf-ipcity` e `cf-ipcountry`. Se alguém chegar ao Traefik sem passar pela Cloudflare (IP público da VPS nas portas 80/443, um domínio sslip.io, ou a porta 4000 publicada), pode forjar esses cabeçalhos: burlar o limite diário de carimbos (IP falso). O app sanitiza cidade e país, mas o IP forjado não tem defesa.
>
> Com o tunnel, a VPS não precisa de nenhuma porta de entrada aberta além do SSH. Bloqueie 80, 443 e 4000 vindas da internet **no firewall do provedor** (por exemplo, o Cloud Firewall da Hetzner). Não confie só no `ufw`: portas publicadas pelo Docker, como as 80/443 do Traefik, passam por fora das regras do `ufw`. Isso protege também o Beholder ERP e os outros apps do mesmo servidor.

- Zero Trust > Networks > Tunnels > (tunnel do Beholder) > Public Hostnames: adicione `estevao.beholder.app.br` com o mesmo serviço dos outros apps, `https://localhost:443` (o Traefik), copiando também as opções de TLS que os outros hostnames usam (por exemplo, "No TLS Verify" ou "Origin Server Name").
- Rules > Transform Rules > Managed Transforms: ative "Add visitor location headers". Isso entrega `cf-ipcity` e `cf-ipcountry`; sem isso o carimbo mostra "algum lugar".
- Network > WebSockets: ligado (necessário para o LiveView).
- O app lê o IP do visitante em `cf-connecting-ip` (só para o limite diário, nunca gravado em disco).

## 5. Verificação

1. O workflow termina verde e a imagem aparece em Packages.
2. `https://estevao.beholder.app.br/pt` abre.
3. No console do navegador, o LiveView conecta uma vez e não reconecta em loop (aba Network > WS com status 101).
4. Ao carimbar o diário, o carimbo mostra a cidade real do visitante.
5. Rodando localmente (sem cabeçalhos da Cloudflare), a página funciona e o carimbo mostra "algum lugar".
6. De uma máquina fora da VPS, confirme que o Traefik não responde pelo IP público (os dois comandos devem falhar por timeout ou conexão recusada):
   ```
   curl -m 5 -sk --resolve estevao.beholder.app.br:443:<ip-da-vps> https://estevao.beholder.app.br/pt
   curl -m 5 -s http://<ip-da-vps>:4000/pt
   ```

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
