# Portfolio

## Desenvolvimento

O ambiente vem do flake (Elixir 1.17 / OTP 27, SQLite, esbuild e Tailwind do
nixpkgs — nada é baixado pelo `assets.setup`):

```sh
nix develop
mix local.hex --force && mix local.rebar --force   # só na primeira vez
mix setup
mix phx.server
```

Depois é só abrir [`localhost:4000`](http://localhost:4000).

## Imagem OCI

```sh
nix build .#image          # result = tarball da imagem ghcr.io/arthurestevaum/portfolio:latest
docker load < result
docker run --rm -p 4000:4000 \
  -e SECRET_KEY_BASE=... -e PHX_HOST=meu.dominio -e DATABASE_PATH=/data/portfolio.db \
  -v portfolio-data:/data ghcr.io/arthurestevaum/portfolio:latest
```

Variáveis obrigatórias: `SECRET_KEY_BASE`, `PHX_HOST`, `DATABASE_PATH`; `PORT`
tem default 4000. Opcional: `BACKUP_DIR` (ex.: `/data/backups`) liga o backup
diário do SQLite (`VACUUM INTO`, 04:00 de Recife, guarda os 14 mais recentes). Opcional: `LISTENBRAINZ_USER` (ex.: `ArthurEstevaum`) liga a música ao vivo na seção "Agora" (o servidor consulta a API pública do ListenBrainz a cada 30 s; sem ela, a seção mostra só o texto). O container roda as migrações e sobe o servidor. Ele roda como
o usuário `1000:1000`: um volume nomeado em `/data` já nasce com esse dono; num
bind mount, o diretório do host precisa ser gravável pelo uid 1000.

Ready to run in production? Please [check our deployment guides](https://hexdocs.pm/phoenix/deployment.html).

## Learn more

* Official website: https://www.phoenixframework.org/
* Guides: https://hexdocs.pm/phoenix/overview.html
* Docs: https://hexdocs.pm/phoenix
* Forum: https://elixirforum.com/c/phoenix-forum
* Source: https://github.com/phoenixframework/phoenix
