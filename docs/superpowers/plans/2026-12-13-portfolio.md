# Portfólio do Estevão Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Portfólio trilíngue (PT/EN/ET) em Phoenix LiveView com a direção visual "Diário de bordo", estante 3D estilizada com fallback 2D, diário de carimbos em tempo real e contador de presença, empacotado como imagem OCI pelo Nix e publicado no Coolify.

**Architecture:** Um app Phoenix 1.8 (`portfolio`). Conteúdo longo em Markdown compilado com NimblePublisher; carimbos em SQLite (`ecto_sqlite3`); tempo real com Phoenix.PubSub + Phoenix.Presence; estante 3D é um hook LiveView que importa Three.js sob demanda por cima de uma estante 2D renderizada no servidor. Flake Nix gera devShell, release e imagem; GitHub Actions publica no GHCR e dispara o Coolify.

**Tech Stack:** Elixir 1.17 / OTP 27, Phoenix 1.8.1, LiveView 1.1, ecto_sqlite3, nimble_publisher, gettext, esbuild (+ splitting), Three.js r170+, Nix flakes (`beamPackages.mixRelease`, `dockerTools.buildLayeredImage`), GitHub Actions, GHCR, Coolify, Cloudflare Tunnel.

**Spec:** `docs/superpowers/specs/2026-12-13-portfolio-design.md` — referência visual e textos iniciais em `docs/reference/direcao-b-verne.dc.html`.

## Global Constraints

- Idiomas: `pt`, `en`, `et`; rotas com prefixo `/:locale`; fallback de conteúdo = `en` com aviso "ainda não traduzido".
- `/` redireciona: cookie `locale` → `Accept-Language` → `en`.
- Tokens: fundo `#F4EDE0`, tinta `#2A2119`, secundário `#5E4E3C`, destaque `#5B2F7A`.
- Fontes self-hosted (woff2): IM Fell (títulos), EB Garamond (corpo), La Belle Aurore (notas manuscritas). Nenhuma requisição a CDN externo em runtime.
- O IP do visitante nunca é gravado em disco (nem banco, nem log de aplicação).
- IP do visitante = cabeçalho `cf-connecting-ip` quando presente; senão `conn.remote_ip`.
- Cidade/país = cabeçalhos `cf-ipcity` / `cf-ipcountry`; ausentes → "algum lugar".
- Um carimbo por visitante por dia; "dia" e horários exibidos no fuso de Recife (UTC−3 fixo, sem horário de verão — decisão do plano).
- Three.js nunca é baixado por quem não se aproxima da estante.
- SQLite = instância única; `DATABASE_PATH` via env.
- Rodapé: "feito com Phoenix LiveView · deploy com Nix".
- Fora da v1: estudos de caso completos, `/uses`, `/colofão`, ⌘K, ES/FR/IT (só na saudação), mensagens livres.

## Review Focus

1. Requisição sem nenhum cabeçalho da Cloudflare (dev, acesso direto ao container) → página funciona, carimbo mostra "algum lugar", limite usa `remote_ip`. Teste em Task 6.
2. Locale desconhecido na URL (`/fr`, `/xx/diario`) → redireciona para o mesmo caminho no locale resolvido, nunca 500. Teste em Task 2.
3. Mesmo visitante em duas abas carimbando ao mesmo tempo, ou cookie apagado → continua um carimbo por dia (cookie OU hash de IP). Teste em Task 6.
4. Virada do dia em Recife (23:59 → 00:00 UTC−3, que é 02:59 → 03:00 UTC) → limite reinicia nessa hora, não à meia-noite UTC. Teste em Task 6.
5. Mesmo visitante com várias abas abertas → contador de presença conta uma pessoa. Teste em Task 5.

---

## File Structure

```
flake.nix, flake.lock                      devShell, release, imagem OCI
.github/workflows/deploy.yml               CI: test → nix build image → GHCR → webhook Coolify
mix.exs, config/*.exs                      gerados + ajustes (sqlite path, gettext locales)
lib/portfolio/
  content.ex                               API pública de conteúdo (projects/now/books por locale, com fallback)
  content/entry.ex                         struct das entradas Markdown
  logbook.ex                               contexto dos carimbos (criar, listar, broadcast)
  logbook/stamp.ex                         schema Ecto
  logbook/rate_limiter.ex                  GenServer + ETS, sal diário
  logbook/kinds.ex                         lista fixa de tipos de carimbo
  recife_time.ex                           helpers de fuso UTC−3
lib/portfolio_web/
  plugs/locale.ex                          resolve/valida locale, redireciona
  plugs/visitor.ex                         visitor_id (cookie), ip, city, country → session
  presence.ex                              Phoenix.Presence
  live/home_live.ex (+ .html.heex)         página principal
  live/logbook_live.ex                     /:locale/diario
  components/site.ex                       header, footer, saudação, relógio
  components/bookshelf.ex                  estante 2D + card "fora da estante"
  components/stamps.ex                     <.stamp> e <.stamp_picker>
priv/content/{pt,en,et}/projects/*.md, now.md
priv/content/books.exs                     lista de livros (dados + status por locale)
priv/static/images/engravings/             gravuras (movidas de assets/)
priv/static/images/stamps/*.svg            8–10 carimbos
priv/static/fonts/*.woff2
priv/gettext/{pt,en,et}/LC_MESSAGES/default.po
assets/js/app.js, assets/js/hooks/bookshelf3d.js, assets/js/bookshelf/scene.js
```

---

### Task 1: Scaffold Phoenix + flake devShell

**Files:**
- Create: projeto via `mix phx.new`, `flake.nix`, `.envrc` (opcional)
- Move: `assets/*.jpg|png` → `priv/static/images/engravings/`

**Interfaces:**
- Produces: app `:portfolio`, módulos `Portfolio`, `PortfolioWeb`, `Portfolio.Repo` (SQLite).

- [ ] **Step 1:** Mover as gravuras: `mkdir -p /tmp/engr && mv assets/* /tmp/engr && rmdir assets`.
- [ ] **Step 2:** `mix phx.new . --app portfolio --module Portfolio --database sqlite3 --no-mailer --no-dashboard` (responder Y para continuar no diretório existente).
- [ ] **Step 3:** `mkdir -p priv/static/images/engravings && mv /tmp/engr/* priv/static/images/engravings/`.
- [ ] **Step 4:** `config/runtime.exs` prod: `database: System.fetch_env!("DATABASE_PATH")`; `check_origin: ["https://" <> host]`.
- [ ] **Step 5:** `flake.nix` com `devShells.default` (elixir_1_17, erlang_27, sqlite, inotify-tools). Outputs de pacote vêm na Task 10.
- [ ] **Step 6:** Run `nix develop -c mix test` → Expected: todos os testes gerados passam.
- [ ] **Step 7:** Commit `chore: scaffold phoenix app e devShell nix`.

### Task 2: Locale (rotas, plug, Gettext)

**Files:**
- Create: `lib/portfolio_web/plugs/locale.ex`, `priv/gettext/{pt,en,et}/LC_MESSAGES/default.po`
- Modify: `lib/portfolio_web/router.ex`, `config/config.exs`
- Test: `test/portfolio_web/plugs/locale_test.exs`

**Interfaces:**
- Produces: `PortfolioWeb.Plugs.Locale.locales/0 :: ["pt","en","et"]`; `PortfolioWeb.Plugs.Locale.resolve(conn) :: String.t()`; assigns `:locale` na conn e na session (`"locale"`); hook `on_mount {PortfolioWeb.Plugs.Locale, :put_locale}` que chama `Gettext.put_locale/2`.
- Rotas: `get "/", RedirectController, :root`; `scope "/:locale"` com `live "/", HomeLive` e `live "/diario", LogbookLive`.

- [ ] **Step 1: Testes que falham**

```elixir
test "/ sem cookie usa Accept-Language", %{conn: conn} do
  conn = conn |> put_req_header("accept-language", "et-EE,et;q=0.9") |> get("/")
  assert redirected_to(conn) == "/et"
end
test "/ com cookie vence o header" do
  conn = build_conn() |> put_req_cookie("locale", "pt") |> put_req_header("accept-language", "en") |> get("/")
  assert redirected_to(conn) == "/pt"
end
test "/ sem nada cai em en", do: assert redirected_to(get(build_conn(), "/")) == "/en"
test "locale desconhecido redireciona mantendo o caminho" do
  assert redirected_to(get(build_conn(), "/fr/diario")) == "/en/diario"
end
test "visitar /pt grava cookie locale=pt" do
  assert get(build_conn(), "/pt").resp_cookies["locale"].value == "pt"
end
```

- [ ] **Step 2:** `mix test test/portfolio_web/plugs/locale_test.exs` → FAIL.
- [ ] **Step 3:** Implementar o plug (valida `params["locale"]`; inválido → redirect para `"/" <> resolve(conn) <> resto_do_caminho`), `RedirectController.root/2`, `gettext` com `locales: ~w(pt en et)`, `default_locale: "en"`.
- [ ] **Step 4:** Testes passam. Placeholder `HomeLive`/`LogbookLive` mínimos que renderizam `<main>` para as rotas existirem.
- [ ] **Step 5:** Commit `feat: rotas por idioma e resolução de locale`.

### Task 3: Conteúdo (NimblePublisher + livros)

**Files:**
- Create: `lib/portfolio/content.ex`, `lib/portfolio/content/entry.ex`, `priv/content/{pt,en,et}/projects/{01-beholder,02-gravador,03-kmp,04-hermex}.md`, `priv/content/{pt,en,et}/now.md`, `priv/content/books.exs`
- Test: `test/portfolio/content_test.exs`

**Interfaces:**
- Produces:
  - `%Portfolio.Content.Entry{id, locale, title, status, tags :: [String.t()], note, body_html, order, fallback? :: boolean}`
  - `Portfolio.Content.projects(locale) :: [Entry.t()]` ordenado por `order`
  - `Portfolio.Content.now(locale) :: Entry.t()`
  - `Portfolio.Content.books(locale) :: [%{id, title, author, status, color, text_color, height, width}]`
- Front matter: `%{id: "beholder", title: "Beholder", status: "beta em breve", tags: [...], note: "o maior até agora!", order: 1}`.
- Textos PT iniciais: copiar do artboard em `docs/reference/direcao-b-verne.dc.html`. EN/ET: só `01-beholder` e `now` em EN como placeholder traduzido; ET vazio (exercita o fallback).
- `books.exs`: lista do `data` do artboard (ids `mosq`, `verne`, `eia`, …) com `status: %{"pt" => ..., "en" => ..., "et" => ...}`.

- [ ] **Step 1: Testes que falham**

```elixir
test "projetos em pt vêm na ordem do front matter" do
  assert Enum.map(Content.projects("pt"), & &1.id) == ~w(beholder gravador kmp hermex)
end
test "entrada sem tradução em et cai em en (ou pt se faltar en) com fallback?" do
  [b | _] = Content.projects("et")
  assert b.fallback? and b.locale == "en"
end
test "livros trazem status no idioma pedido, com fallback en" do
  assert %{status: s} = Enum.find(Content.books("pt"), &(&1.id == "verne"))
  assert s == "lendo agora, em francês"
end
```

- [ ] **Step 2:** Rodar → FAIL.
- [ ] **Step 3:** Implementar com `use NimblePublisher, from: "priv/content/**/*.md", build: Entry, as: :entries`; locale derivado do caminho. Ordem de fallback: locale → `en` → `pt`.
- [ ] **Step 4:** Testes passam. Commit `feat: conteúdo em markdown por idioma`.

### Task 4: Visual e página principal (sem estante/carimbos)

**Files:**
- Create: `lib/portfolio_web/components/site.ex`, `lib/portfolio_web/live/home_live.ex`, `home_live.html.heex`, `lib/portfolio/recife_time.ex`, `priv/static/fonts/*.woff2`
- Modify: `assets/css/app.css`, `lib/portfolio_web/components/layouts/root.html.heex`
- Test: `test/portfolio_web/live/home_live_test.exs`, `test/portfolio/recife_time_test.exs`

**Interfaces:**
- Produces: `Portfolio.RecifeTime.now() :: NaiveDateTime.t()`, `RecifeTime.today() :: Date.t()`, `RecifeTime.to_local(DateTime.t()) :: NaiveDateTime.t()` (offset fixo −10800 s). `<.site_header locale presence_count current_path>`, `<.site_footer>`, `<.greeting>` (rotação client-side via hook `Greeting`, 2600 ms, ciclo Olá/Hello/Tere/¡Hola!/Bonjour !/Ciao!). Seções com ids `sobre`, `projetos`, `estante`, `agora`, `diario`, `contato`.
- Layout: reproduzir o artboard B (cabeçalho, hero com coordenadas "8°03′S · 34°54′O · Recife, HH:MM" atualizado a cada minuto, Fig. 1 com gravura, Sobre, cards em romanos, Agora/Trilha, Contato, rodapé). Seletor PT/EN/ET troca prefixo mantendo o caminho. `<html lang>` = locale; `<link rel="alternate" hreflang>` para os três. Imagens em WebP com `srcset` (converter com `cwebp` no devShell, commitar os .webp). Currículo: `PortfolioWeb.Components.Site.cv_path(locale) :: String.t()` → `/cv/cv-<locale>.pdf` se existir em `priv/static/cv/`, senão `/cv/cv-en.pdf` (placeholder PDF de uma página até o Estevão fornecer); teste: `cv_path("et") == "/cv/cv-en.pdf"` quando só existe o EN.

- [ ] **Step 1: Testes que falham**

```elixir
test "home em pt mostra seções e projetos", %{conn: conn} do
  {:ok, _v, html} = live(conn, "/pt")
  for id <- ~w(sobre projetos estante agora diario contato), do: assert html =~ ~s(id="#{id}")
  assert html =~ "Construo backends em Elixir que aguentam o tranco."
  assert html =~ "deploy com Nix"
end
test "home em et mostra aviso de fallback no projeto sem tradução" do
  {:ok, _v, html} = live(build_conn(), "/et")
  assert html =~ ~s(data-fallback="true")
end
test "hreflang para os três idiomas" do
  html = build_conn() |> get("/en") |> html_response(200)
  for l <- ~w(pt en et), do: assert html =~ ~s(hreflang="#{l}")
end
test "RecifeTime.to_local subtrai 3h" do
  assert RecifeTime.to_local(~U[2026-12-14 02:59:00Z]) == ~N[2026-12-13 23:59:00]
end
```

- [ ] **Step 2:** Rodar → FAIL. **Step 3:** Implementar. Strings de UI via `gettext`; preencher `.po` de pt/en/et (ET pode ficar com msgstr vazio = fallback do Gettext).
- [ ] **Step 4:** Testes passam; `mix phx.server` e conferir no navegador contra o artboard (desktop e 375 px de largura, sem scroll horizontal).
- [ ] **Step 5:** Commit `feat: página principal na direção diário de bordo`.

### Task 5: Presença ("N pessoas aqui agora")

**Files:**
- Create: `lib/portfolio_web/presence.ex`, `lib/portfolio_web/plugs/visitor.ex`
- Modify: `application.ex`, `router.ex` (pipeline `:browser` ganha `Visitor`), `home_live.ex`, `logbook_live.ex`
- Test: `test/portfolio_web/presence_test.exs`

**Interfaces:**
- Produces: `PortfolioWeb.Plugs.Visitor` grava na session `"visitor_id"` (cookie assinado `vid`, 32 bytes base64, 1 ano), `"ip"` (string), `"city"`, `"country"`. Tópico `"site:presence"`, chave = `visitor_id`. `PortfolioWeb.Presence.count() :: non_neg_integer()` = número de chaves.
- O IP fica só na session em memória do processo, nunca logado (configurar `Plug.Logger`/Phoenix para não logar `remote_ip`; não incluir em metadata).

- [ ] **Step 1: Teste que falha**

```elixir
test "duas abas do mesmo visitante contam uma pessoa" do
  conn = build_conn() |> get("/pt")              # gera cookie vid
  {:ok, _a, _} = live(recycle(conn), "/pt")
  {:ok, b, _} = live(recycle(conn), "/pt")
  assert render(b) =~ ~s(data-presence-count="1")
end
test "dois visitantes contam dois" do
  {:ok, _a, _} = live(build_conn(), "/pt")
  {:ok, b, _} = live(build_conn(), "/pt")
  assert render(b) =~ ~s(data-presence-count="2")
end
```

- [ ] **Step 2:** FAIL. **Step 3:** Implementar (`track` só quando `connected?`, `handle_info %{event: "presence_diff"}` recalcula). **Step 4:** PASS. **Step 5:** Commit `feat: contador de presença`.

### Task 6: Carimbos — dados, limite diário, tempo real

**Files:**
- Create: `lib/portfolio/logbook.ex`, `logbook/stamp.ex`, `logbook/rate_limiter.ex`, `logbook/kinds.ex`, migration `create_stamps`
- Test: `test/portfolio/logbook_test.exs`, `test/portfolio/logbook/rate_limiter_test.exs`

**Interfaces:**
- Produces:
  - `Portfolio.Logbook.Kinds.all() :: [atom]` = `~w(anchor compass balloon octopus diving_bell ice_yacht elephant nautilus)a` (8).
  - Tabela `stamps`: `kind :string`, `city :string null`, `country_code :string(2) null`, `rotation :float` (−8..8 graus), `offset_x :integer`, `offset_y :integer` (−6..6 px), `inserted_at :utc_datetime`. Sem coluna de IP.
  - `Logbook.stamp(visitor :: %{id: String.t(), ip: String.t(), city: String.t() | nil, country: String.t() | nil}, kind :: atom) :: {:ok, Stamp.t()} | {:error, :already_stamped_today | Ecto.Changeset.t()}` — broadcast `{:new_stamp, stamp}` em `"logbook"`.
  - `Logbook.recent(n :: pos_integer) :: [Stamp.t()]`; `Logbook.by_day(page :: pos_integer, per_page \\ 50) :: [{Date.t(), [Stamp.t()]}]` (dia em Recife, mais recente primeiro).
  - `Logbook.RateLimiter.claim(visitor_id, ip, now \\ DateTime.utc_now()) :: :ok | :already` — ETS com chaves `{:vid, id}` e `{:ip, sha256(sal_do_dia <> ip)}`; sal aleatório regenerado quando muda `RecifeTime.today()`; tabela limpa na troca do dia; operação atômica via GenServer.call.
  - `PortfolioWeb.Plugs.Visitor` (Task 5) lê `cf-connecting-ip` / `cf-ipcity` / `cf-ipcountry`.

- [ ] **Step 1: Testes que falham**

```elixir
test "segundo carimbo do mesmo visitante no mesmo dia é recusado" do
  v = %{id: "a", ip: "1.1.1.1", city: "Tallinn", country: "EE"}
  assert {:ok, _} = Logbook.stamp(v, :anchor)
  assert {:error, :already_stamped_today} = Logbook.stamp(v, :compass)
end
test "cookie novo com mesmo IP também é recusado" do
  {:ok, _} = Logbook.stamp(%{id: "a", ip: "2.2.2.2", city: nil, country: nil}, :anchor)
  assert {:error, :already_stamped_today} = Logbook.stamp(%{id: "b", ip: "2.2.2.2", city: nil, country: nil}, :anchor)
end
test "chamadas simultâneas: só uma passa" do
  v = %{id: "c", ip: "3.3.3.3", city: nil, country: nil}
  results = 1..10 |> Task.async_stream(fn _ -> Logbook.stamp(v, :octopus) end) |> Enum.map(fn {:ok, r} -> r end)
  assert Enum.count(results, &match?({:ok, _}, &1)) == 1
end
test "limite reinicia à meia-noite de Recife (03:00 UTC)" do
  assert :ok = RateLimiter.claim("d", "4.4.4.4", ~U[2026-12-14 02:59:00Z])
  assert :already = RateLimiter.claim("d", "4.4.4.4", ~U[2026-12-14 02:59:59Z])
  assert :ok = RateLimiter.claim("d", "4.4.4.4", ~U[2026-12-14 03:00:00Z])
end
test "carimbo sem cidade nem país é aceito" do
  assert {:ok, %{city: nil, country_code: nil}} = Logbook.stamp(%{id: "e", ip: "5.5.5.5", city: nil, country: nil}, :balloon)
end
test "nenhuma coluna guarda IP" do
  refute Enum.any?(Stamp.__schema__(:fields), &(&1 |> to_string() |> String.contains?("ip")))
end
test "kind fora da lista é recusado", do: assert {:error, %Ecto.Changeset{}} = Logbook.stamp(%{id: "f", ip: "6.6.6.6", city: nil, country: nil}, :dragon)
test "stamp faz broadcast" do
  Phoenix.PubSub.subscribe(Portfolio.PubSub, "logbook")
  {:ok, s} = Logbook.stamp(%{id: "g", ip: "7.7.7.7", city: "Recife", country: "BR"}, :anchor)
  assert_receive {:new_stamp, ^s}
end
```

Teste do plug (em `test/portfolio_web/plugs/visitor_test.exs`): sem cabeçalhos CF → `ip` = `"127.0.0.1"`, `city`/`country` = `nil`; com `cf-connecting-ip: 9.9.9.9`, `cf-ipcity: Tallinn`, `cf-ipcountry: EE` → session reflete os três.

- [ ] **Step 2:** FAIL. **Step 3:** Implementar (o limitador é consultado antes do insert; se o insert falhar por changeset, o claim é desfeito). **Step 4:** PASS. **Step 5:** Commit `feat: carimbos com limite diário e broadcast`.

### Task 7: Carimbos — UI (home e /diario) e SVGs

**Files:**
- Create: `lib/portfolio_web/components/stamps.ex`, `lib/portfolio_web/live/logbook_live.ex`, `priv/static/images/stamps/{anchor,compass,balloon,octopus,diving_bell,ice_yacht,elephant,nautilus}.svg`
- Modify: `home_live.ex/.heex`
- Test: `test/portfolio_web/live/logbook_live_test.exs`

**Interfaces:**
- Consumes: `Logbook.stamp/2`, `recent/1`, `by_day/2`, `Kinds.all/0`, session `"visitor_id"`/`"ip"`/`"city"`/`"country"`.
- Produces: `<.stamp stamp={s} locale={l}/>` (SVG em `<img>` com `transform: rotate(rotation) translate(offset)` + legenda), `<.stamp_picker kinds={...} disabled={bool}/>` (botões `phx-click="stamp" phx-value-kind`). Legenda via gettext: `"um viajante de %{city} passou por aqui às %{time}"`; sem cidade e com país → nome do país; sem nada → `"um viajante de algum lugar…"`.
- SVGs: traço de gravura monocromático em `#5B2F7A`, `viewBox="0 0 120 120"`, borda circular ou serrilhada de carimbo, filtro `feTurbulence`+`feDisplacementMap` leve para tinta borrada. Um arquivo por tipo.

- [ ] **Step 1: Testes que falham**

```elixir
test "carimbar mostra o carimbo pra outro visitante na hora" do
  {:ok, a, _} = live(build_conn() |> init_test_session(%{"visitor_id" => "x", "ip" => "1.2.3.4", "city" => "Tallinn", "country" => "EE"}), "/pt")
  {:ok, b, _} = live(build_conn(), "/pt")
  a |> element(~s(#diario button[phx-value-kind="anchor"])) |> render_click()
  assert render(b) =~ "Tallinn"
end
test "depois de carimbar, o seletor fica desabilitado e mostra mensagem" do
  {:ok, a, _} = live(build_conn() |> init_test_session(%{"visitor_id" => "y", "ip" => "1.2.3.5"}), "/pt")
  html = a |> element(~s(#diario button[phx-value-kind="compass"])) |> render_click()
  assert html =~ ~s(data-stamped="true")
end
test "home mostra no máximo 4 carimbos recentes"
test "/pt/diario agrupa por dia em Recife"
test "legenda sem cidade e sem país diz 'algum lugar'"
```

- [ ] **Step 2:** FAIL. **Step 3:** Implementar; LiveView assina `"logbook"` quando conectado e faz `stream_insert` no topo. **Step 4:** PASS + conferência visual. **Step 5:** Commit `feat: diário de carimbos na home e em /diario`.

### Task 8: Estante 2D (base no servidor)

**Files:**
- Create: `lib/portfolio_web/components/bookshelf.ex`
- Modify: `home_live.ex/.heex`
- Test: `test/portfolio_web/live/bookshelf_test.exs`

**Interfaces:**
- Consumes: `Content.books(locale)`.
- Produces: `<.bookshelf books={...} picked={id | nil}/>` renderiza `<section id="estante" phx-hook="Bookshelf3D" data-books={Jason.encode!(books)} data-picked={picked}>`, contendo `<div data-shelf-2d>` com cada livro como `<button data-book-id phx-click="pick_book" phx-value-id aria-pressed>` (altura/largura/cor do artboard) e o card `<aside id="fora-da-estante" aria-live="polite">`.
- Evento `"pick_book"`: mesmo id → `picked = nil` (devolve); outro → troca. Hook 3D (Task 9) envia o mesmo evento.

- [ ] **Step 1: Testes que falham**

```elixir
test "clicar num livro mostra título, autor e status" do
  {:ok, v, _} = live(build_conn(), "/pt")
  html = v |> element(~s(button[data-book-id="verne"])) |> render_click()
  assert html =~ "Voyage au centre de la Terre" and html =~ "Júlio Verne"
end
test "clicar de novo devolve o livro" do
  {:ok, v, _} = live(build_conn(), "/pt")
  v |> element(~s(button[data-book-id="verne"])) |> render_click()
  html = v |> element(~s(button[data-book-id="verne"])) |> render_click()
  refute html =~ ~s(aria-pressed="true")
end
test "id inexistente é ignorado sem quebrar" do
  {:ok, v, _} = live(build_conn(), "/pt")
  assert render_hook(v, "pick_book", %{"id" => "nope"}) =~ ~s(id="estante")
end
```

- [ ] **Step 2:** FAIL. **Step 3:** Implementar. **Step 4:** PASS. **Step 5:** Commit `feat: estante 2D com livro fora da estante`.

### Task 9: Estante 3D (hook + Three.js sob demanda)

**Files:**
- Create: `assets/js/hooks/bookshelf3d.js`, `assets/js/bookshelf/scene.js`
- Modify: `assets/js/app.js`, `config/config.exs` (esbuild: `--format=esm --splitting --outdir=../priv/static/assets/js`), root layout (`<script type="module">`), `assets/package.json` (dependência `three`)
- Test: verificação no navegador (sem teste automatizado do 3D na v1, conforme spec)

**Interfaces:**
- Consumes: `data-books`, `data-picked`, botões `data-book-id` (Task 8), evento `pick_book`.
- Produces: hook `Bookshelf3D`:
  - `mounted()`: se `!supportsWebGL() || matchMedia("(prefers-reduced-motion: reduce)").matches || innerWidth < 640 || (navigator.hardwareConcurrency ?? 4) < 4` → não faz nada (fica o 2D). Senão `IntersectionObserver` com `rootMargin: "400px"`; ao cruzar, `const { createScene } = await import("../bookshelf/scene.js")`.
  - `createScene(container, books, { onPick(id), onHover(id) }) :: { setPicked(id|null), destroy() }`.
  - Quando a cena monta: adiciona classe `is-3d` à seção (CSS esconde visualmente o `[data-shelf-2d]` mas mantém os botões acessíveis — `sr-only`), canvas `aria-hidden="true"`.
  - `updated()`: `scene.setPicked(this.el.dataset.picked || null)`. `destroyed()`: `scene.destroy()`.
- Cena: `PerspectiveCamera` fixa (fov 30, frontal), sem controles; estante de caixas (tábuas, laterais, fundo) em `MeshToonMaterial` com `gradientMap` de 3 tons; contorno por `BackSide` escalado em `#2A2119`; livros = caixas com textura de lombada gerada em `CanvasTexture` (título vertical em EB Garamond); fundo transparente sobre `#F4EDE0`; luz direcional + ambiente quentes. Hover: livro avança 0.15× profundidade; pick: avança 0.7× em ~300 ms (easeOutCubic); raycaster para hover/click; `renderer.setPixelRatio(Math.min(devicePixelRatio, 2))`; renderiza só quando algo muda (sem loop contínuo).

- [ ] **Step 1:** `cd assets && npm i three` (versão exata no package.json).
- [ ] **Step 2:** Implementar hook + cena.
- [ ] **Step 3:** `mix assets.build` → `priv/static/assets/js/` contém `app.js` e um chunk separado com three; `app.js` < 150 KB.
- [ ] **Step 4:** No navegador: (a) Network: chunk do three só baixa ao rolar até a estante; (b) clique/hover funcionam e o card atualiza; (c) com `prefers-reduced-motion` emulado e em 375 px aparece o 2D; (d) Tab percorre os livros e Enter tira da estante com o 3D ativo.
- [ ] **Step 5:** Commit `feat: estante 3D estilizada com fallback 2D`.

### Task 10: Release e imagem OCI com Nix

**Files:**
- Modify: `flake.nix`, `lib/portfolio/release.ex` (gerado por `mix phx.gen.release`, sem `--docker`), `rel/overlays/bin/server`
- Test: smoke test local

**Interfaces:**
- Produces: `packages.x86_64-linux.default` = release via `beamPackages.mixRelease` (deps via `fetchMixDeps` com hash fixo; assets: `mix assets.deploy` no `preBuild` com esbuild/tailwind do nixpkgs e `node_modules` de `three` via `buildNpmPackage` ou `importNpmLock`); `packages.x86_64-linux.image` = `dockerTools.buildLayeredImage { name = "ghcr.io/arthurestevaum/portfolio"; config.Cmd = ["/bin/sh" "-c" "bin/migrate && bin/server"]; config.ExposedPorts."4000/tcp" = {}; config.Env = ["LANG=C.UTF-8" "PHX_SERVER=true"]; }` com `cacert`, `bash`, `coreutils` mínimos.
- Env exigidas em runtime: `SECRET_KEY_BASE`, `PHX_HOST`, `DATABASE_PATH`, `PORT` (default 4000).

- [ ] **Step 1:** `nix build .#image` → Expected: `result` é um tarball.
- [ ] **Step 2:** `docker load < result && docker run --rm -e SECRET_KEY_BASE=$(mix phx.gen.secret) -e PHX_HOST=localhost -e DATABASE_PATH=/data/p.db -v /tmp/pdata:/data -p 4000:4000 ghcr.io/arthurestevaum/portfolio:latest` → `curl -sI localhost:4000/pt` responde 200; `curl -sI localhost:4000/` responde 302.
- [ ] **Step 3:** Commit `build: release e imagem OCI via nix`.

### Task 11: CI, GHCR e Coolify

**Files:**
- Create: `.github/workflows/deploy.yml`, `docs/deploy.md`
- Test: execução do workflow

**Interfaces:**
- Workflow em push na `main`: job `test` (`nix develop -c mix test`, `mix format --check-formatted`, `mix compile --warnings-as-errors`) → job `image` (`cachix/install-nix-action`, `nix build .#image`, `skopeo copy docker-archive:result docker://ghcr.io/arthurestevaum/portfolio:${{ github.sha }}` e `:latest`, login com `GITHUB_TOKEN`, `permissions: packages: write`) → `curl -fsS -X GET "$COOLIFY_WEBHOOK" -H "Authorization: Bearer $COOLIFY_TOKEN"` (secrets do repositório).
- `docs/deploy.md`: passos manuais no Coolify (recurso "Docker Image" apontando para `ghcr.io/arthurestevaum/portfolio:latest`, credencial do GHCR, volume persistente em `/data`, envs, porta 4000, webhook) e na Cloudflare (hostname público do tunnel → serviço do container; ativar Managed Transform "Add visitor location headers"; WebSockets ligados).

- [ ] **Step 1:** Criar repositório `ArthurEstevaum/portfolio` no GitHub (privado ou público — perguntar ao Estevão antes) e push.
- [ ] **Step 2:** Push dispara o workflow → Expected: jobs verdes, imagem aparece em Packages.
- [ ] **Step 3:** Seguir `docs/deploy.md` no Coolify/Cloudflare (Estevão faz os passos de painel) → `https://<domínio>/pt` abre, LiveView conecta (sem reconexões em loop), carimbo mostra cidade real.
- [ ] **Step 4:** Commit `ci: build nix, ghcr e deploy no coolify`.

### Task 12: Backup do SQLite

**Files:**
- Create: `lib/portfolio/backup.ex` (GenServer agendado)
- Test: `test/portfolio/backup_test.exs`

**Interfaces:**
- Produces: `Portfolio.Backup.run(dest_dir :: Path.t()) :: {:ok, Path.t()}` executa `VACUUM INTO '<dest>/stamps-YYYY-MM-DD.db'` via `Repo.query!`; mantém os 14 mais recentes. Agendado diariamente às 04:00 Recife quando `BACKUP_DIR` está definido.

- [ ] **Step 1: Teste:** `run(tmp)` cria arquivo que abre e contém a tabela `stamps`; com 16 arquivos antigos, sobram 14.
- [ ] **Step 2:** FAIL → implementar → PASS.
- [ ] **Step 3:** Commit `feat: backup diário do sqlite`.
