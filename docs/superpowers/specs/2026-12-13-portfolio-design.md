# Portfólio do Estevão — design

Data: 2026-12-13
Referência visual: artefato "Portfólio Estevão — duas direções" (https://claude.ai/artifact/RF7bvcg9MqxEYYAWQkJuyA), artboard **B — Diário de bordo (Verne)** e **B — Atalhos: máquina de escrever**.
O código do artboard B (markup, textos, tokens, estante 2D, dados dos livros) está copiado em `docs/reference/direcao-b-verne.dc.html` — é a fonte dos textos iniciais e do fallback 2D; não é preciso abrir o artefato.
Gravuras de domínio público já separadas em `assets/` (só imagens; o repositório não tem código nem commits ainda). Ao gerar o app Phoenix, mover as gravuras para `priv/static/images/engravings/` antes, pra não colidirem com o `assets/` de JS/CSS do gerador.

## Intenção

Portfólio pessoal de um dev backend Elixir em Recife, aberto a vagas em Elixir. O site é, ele mesmo, uma amostra de trabalho: feito em Phoenix LiveView, com recursos em tempo real que só fazem sentido nessa stack (presença e diário de carimbos), e com um toque pessoal (estante 3D de livros, estética de diário de bordo à la Júlio Verne).

Quem visita: recrutadores e devs (precisam entender rápido quem ele é e o que já construiu), e curiosos que chegam pelo GitHub/LinkedIn.

## Objetivos

- Comunicar em segundos: "constrói backends em Elixir que aguentam o tranco", projetos reais, contato.
- Mostrar Elixir/Phoenix em produção: tempo real (PubSub, Presence), código-fonte organizado, deploy com Nix.
- Ter personalidade: direção visual B (papel envelhecido, gravuras, tipografia de época), estante 3D estilizada, diário de carimbos.
- Funcionar em PT, EN e ET, com URL própria por idioma.

## Não-objetivos (primeira versão)

- Páginas completas de estudo de caso (só o card do projeto na home; o link "Ler estudo de caso" fica oculto ou aponta pra âncora até existir).
- `/uses`, `/colofão`.
- Atalhos de teclado ⌘K / "máquina de escrever" (fica pra v2; o botão "⌘K atalhos" do cabeçalho não aparece na v1).
- Painel de administração, edição pelo navegador.
- Idiomas ES, FR, IT (só aparecem na saudação animada).
- Mensagens livres de visitantes.

## Anti-objetivos (seria fracasso mesmo funcionando)

- Conteúdo ofensivo ou spam visível na página. Por isso não há texto livre de visitante.
- Página pesada ou lenta por causa do 3D: o Three.js não pode atrasar o primeiro conteúdo nem ser baixado por quem não chega na estante.
- Estante inacessível: tem que dar pra escolher livro pelo teclado e por leitor de tela.
- Guardar dado pessoal de visitante (IP, fingerprint) em disco.
- Fotorrealismo/visual genérico de "demo de Three.js" destoando das gravuras.

## Restrições

- Stack: Elixir, Phoenix (versão estável atual) com LiveView, esbuild e Tailwind padrão do gerador (ou CSS puro, a critério do builder, desde que reproduza a direção B).
- Banco: SQLite via `ecto_sqlite3`.
- Hospedagem: VPS existente do Estevão, que roda Coolify (containers Docker) e é exposta por um Cloudflare Tunnel. Não há NixOS nem Caddy no servidor; TLS fica com a Cloudflare.
- Nada de serviço externo em tempo de execução (sem API de geolocalização, sem analytics de terceiros, sem fontes do Google CDN: fontes self-hosted).

## Abordagens consideradas

1. **Textos em arquivos + carimbos em SQLite** — conteúdo em Markdown no repositório (NimblePublisher, compilado no build), carimbos em SQLite, Three.js num hook carregado sob demanda, release empacotada pelo Nix. Edição = commit + deploy. **Escolhida**: menor superfície de manutenção, combina com autor único que vive no git, e o repositório em si vira vitrine.
2. **Tudo em Postgres com painel admin** — edita pelo navegador, mas exige CRUD, login, editor trilíngue e mais um serviço. Esforço que não se paga para um autor só.
3. **Carimbos só em memória** — mais simples, mas o diário some a cada deploy. Descartada.

Também decidido antes: Phoenix LiveView em vez de site estático (o tempo real seria serviço à parte) ou React/Angular (não ajudam no 3D o suficiente e não mostram a stack que ele vende). O 3D não pesou na escolha: é Three.js em qualquer caso.

## O site, seção por seção

Todas as rotas abaixo existem sob `/:locale` (`pt`, `en`, `et`).

### Cabeçalho
Monograma "E.", links âncora (Projetos, Fora do expediente, Diário, Contato), seletor de idioma PT/EN/ET (troca de URL mantendo a página), contador "N pessoas aqui agora" (Presence).

### Hero
Coordenadas "8°03′S · 34°54′O · Recife, {hora local de Recife ao vivo}", nome, frase-título, gravura com legenda (Fig. 1). Saudação animada girando entre Olá/Hello/Tere/¡Hola!/Bonjour !/Ciao! — decorativa, independe do idioma do site.

### Sobre
Texto curto + botões "Ver projetos" e "Baixar currículo (PDF)". Um PDF por idioma; se faltar, cai no EN.

### Projetos
Quatro cards numerados em romanos (Beholder, Gravador assinado, KMP sem Android Studio, Hermex), com status, descrição, tecnologias e nota manuscrita. Conteúdo vem de `content/<locale>/projects/*.md`. Texto inicial: o do artefato.

### Fora do expediente — estante 3D
- Câmera fixa, vista frontal, sem órbita/zoom. Estante de madeira estilizada (tábuas, laterais, fundo, sombra de contato), livros como caixas com lombada legível.
- Estilo: sombreamento chapado/toon suave, contorno leve, paleta da direção B. Nada de fotorrealismo.
- Interação: hover desliza o livro levemente pra fora (affordance); clique desliza o livro pra fora por completo (animação curta, ~300ms) e mostra o card "fora da estante" (título, autor, status). Clicar de novo ou em outro livro devolve.
- Dados dos livros vêm do servidor (`content/books.*` — formato a critério do builder; campos: id, título, autor, status por idioma, cor, tamanho). O hook recebe a lista; clique manda evento ao LiveView; o card é markup do LiveView, não do canvas.
- Acessibilidade: os livros também existem como botões reais (lista sobreposta/oculta visualmente) para teclado e leitor de tela.
- Fallback 2D (a estante do artefato, em HTML/CSS): usada quando não há WebGL, quando `prefers-reduced-motion: reduce`, e em telas estreitas/aparelhos fracos (heurística a critério do builder). O 2D é o markup base renderizado pelo servidor; o 3D é melhoria progressiva por cima.
- Three.js só é baixado quando a seção se aproxima da viewport (import dinâmico + IntersectionObserver).

### Agora / Trilha de trabalho
Lista curta (lendo, estudando, idiomas) + texto da trilha. `content/<locale>/now.md`.

### Diário de bordo (carimbos)
Substitui o "Livro de visitas" do artefato.
- Visitante escolhe um carimbo de uma coleção fixa (8–10: âncora, bússola, balão, polvo, sino de mergulho, trenó a vela, elefante, …) e carimba.
- O carimbo aparece na hora pra todos (PubSub) com cidade aproximada e hora: "um viajante de Tallinn passou por aqui às 14:03" (traduzido por idioma; hora no fuso de Recife ou do visitante — ver "Deixado ao builder").
- Ilustrações dos carimbos: desenhadas pelo builder como SVG simples (decisão do Claude, não do Estevão); podem ser trocadas depois sem mudar código, um arquivo por tipo.
- Visual: SVG em traço de gravura, tinta levemente borrada, rotação/deslocamento aleatório pequeno a cada carimbo (guardado no registro, pra ser estável).
- Home: últimos 3–4 carimbos + link "ver diário completo" → `/:locale/diario`, carimbos agrupados por dia, paginação simples.
- Localização: cidade/país lidos dos cabeçalhos que a Cloudflare adiciona (`cf-ipcity`, `cf-ipcountry`, via a regra gerenciada "Add visitor location headers"). Sem base GeoIP no servidor. Sem cidade → só o país; sem nada → "um viajante de algum lugar". **O IP nunca é gravado em disco.**
- IP do visitante (para o limite diário): vem de `CF-Connecting-IP`, já que atrás do Tunnel o `remote_ip` é sempre o do cloudflared.
- Limite: um carimbo por visitante por dia — cookie assinado + limite em memória por hash de IP com sal diário (ETS, não persistido).
- Tabela `stamps`: id, kind, city, country_code, rotation, offset_x, offset_y, inserted_at.

### Contato e rodapé
"Vamos conversar?", e-mail, GitHub, LinkedIn, currículo. Rodapé: "feito com Phoenix LiveView · deploy com Nix", créditos das fontes e gravuras.

## Idiomas

- Rotas com prefixo `/pt`, `/en`, `/et`. `/` redireciona: cookie de escolha anterior → `Accept-Language` → `en`.
- Textos curtos (UI): Gettext.
- Textos longos: Markdown por idioma em `content/<locale>/…`.
- Falta de tradução: usa EN com aviso discreto ("ainda não traduzido"). Permite publicar antes de traduzir tudo.
- `hreflang` entre as versões; `<html lang>` correto.

## Visual (direção B)

Tokens do artefato: fundo `#F4EDE0`, tinta `#2A2119`, texto secundário `#5E4E3C`, destaque `#5B2F7A`. Fontes: IM Fell (títulos), EB Garamond (corpo), La Belle Aurore (notas manuscritas), self-hosted (woff2). Gravuras em `assets/` (otimizar para web: WebP/AVIF, tamanhos responsivos). O artboard do artefato é a referência de layout e tom; não precisa ser pixel-perfect.

## Infra e deploy

- Flake Nix no repositório para o ambiente de desenvolvimento (Elixir, sqlite).
- App roda como um container no Coolify, uma única instância (SQLite não aceita várias).
- Imagem: construída pelo Nix (decisão do Estevão). O flake expõe a release (`mixRelease`) e uma imagem OCI (`dockerTools.buildLayeredImage` ou nix2container, a critério do builder). Não há Dockerfile.
- CI (decisão do Claude: GitHub Actions + GitHub Container Registry, supondo o repositório no GitHub): a cada push na `main`, roda os testes, constrói a imagem com Nix, publica em `ghcr.io/<usuário>/portfolio` com tag do commit e `latest`, e chama o webhook de deploy do Coolify. O Coolify só baixa e roda a imagem (credencial do GHCR cadastrada nele se o pacote for privado).
- SQLite num volume persistente do Coolify; `DATABASE_PATH` aponta pra ele. Migrações rodam no start da release.
- Segredos (`SECRET_KEY_BASE`, `PHX_HOST`) como variáveis de ambiente do Coolify.
- Cloudflare Tunnel encaminha o domínio para o container; WebSocket do LiveView precisa passar pelo tunnel (`check_origin` com o domínio público).
- Backup diário do SQLite (`sqlite3 .backup` para outro volume ou Litestream — a critério do builder).

## Conteúdo pendente (placeholders até o Estevão fornecer)

Domínio, e-mail de contato, links GitHub/LinkedIn, currículos em PDF, lista definitiva de livros, legendas das gravuras, traduções EN e ET dos textos longos.

## Deixado ao builder

- Tailwind vs CSS puro; organização de módulos e contextos.
- Formato do arquivo de livros e esquema exato do front matter.
- Modelagem 3D (geometria procedural vs modelo `.glb`), técnica de toon/contorno.
- Heurística de "aparelho fraco" para o fallback 2D.
- Fuso exibido nos carimbos.
- Litestream vs backup simples.
- Testes: ExUnit/LiveViewTest para rotas, idiomas, carimbos (limite diário, broadcast) e fallback; sem testes visuais do 3D na v1.
