# Música ao vivo via ListenBrainz — design curto

Data: 2026-12-15. Branch: `musica-listenbrainz`.

## Intenção
A coluna "Trilha de trabalho" da seção Agora é só um texto fixo. O Estevão quer que um visitante curioso veja o que ele está ouvindo agora, ou o que ouviu por último, atualizando sozinho. Ele ouve pelo Qobuz (qobuz-player TUI, QBZ, web player) e os scrobbles chegam ao ListenBrainz (usuário `ArthurEstevaum`, ~7 mil escutas; o Last.fm foi descartado porque a API exige plano Pro).

## Objetivos
- Mostrar "tocando agora" (artista, música, álbum) quando houver; senão "última música há X min/h/dias".
- Mostrar os 3 artistas mais ouvidos no mês, quando o ListenBrainz tiver as estatísticas.
- Atualizar para todos os visitantes conectados sem recarregar (LiveView + PubSub).
- Manter o texto atual da trilha como uma linha de introdução.

## Não-objetivos
- Capas de álbum (exigiriam requisição externa no navegador do visitante; o site não faz nenhuma).
- Histórico longo, gráficos, links para cada música.

## Anti-objetivos
- O visitante nunca chama a API do ListenBrainz: só o servidor, num único processo, não importa quantos visitantes.
- Falha ou lentidão do ListenBrainz nunca quebra nem atrasa a página.
- Texto vindo da API nunca é renderizado como HTML.

## Abordagens consideradas
1. **Um GenServer que consulta a API e faz broadcast via PubSub** (escolhida): uma consulta a cada 30 s, independente do número de visitantes; LiveViews só assinam o tópico.
2. Cada LiveView consulta a API ao montar: multiplica requisições pelo número de visitantes e bate no limite de 30 req/10 s do ListenBrainz. Descartada.
3. Hook JS no navegador chamando a API: requisição externa do visitante e sem tempo real compartilhado. Descartada.

## Fontes de dados (API pública, sem token)
- `GET https://api.listenbrainz.org/1/user/{user}/playing-now` → `payload.listens[0].track_metadata` (`artist_name`, `track_name`, `release_name`).
- `GET .../1/user/{user}/listens?count=1` → `payload.listens[0]` com `listened_at` (unix) e `track_metadata`.
- `GET .../1/stats/user/{user}/artists?range=this_month&count=3` → `payload.artists[]` (`artist_name`, `listen_count`). Responde **204** quando as estatísticas ainda não foram calculadas (é o caso hoje): tratar como lista vazia.
- Limite: 30 requisições por ~10 s (cabeçalhos `X-RateLimit-*`). Nosso uso: ≤ 2 req a cada 30 s + 1 por hora.

## Comportamento
- `LISTENBRAINZ_USER` (env, runtime.exs prod). Sem ela, o processo não sobe e a seção mostra só o texto atual. Em dev, padrão `ArthurEstevaum`. Em test, nunca acessa a rede.
- Atualizações: agora tocando/última a cada 30 s; artistas do mês a cada 1 h. Broadcast só quando o estado muda.
- Erro de rede, timeout (5 s), status inesperado ou JSON inválido: mantém o último estado bom e registra um log de aviso; nunca derruba o processo por erro esperado.
- Texto da API: só strings UTF-8 válidas, sem caracteres de controle, cortadas em 120 graphemes; campos ausentes viram `nil` e não aparecem.
- "Há quanto tempo": calculado no render a partir de `listened_at`, com o relógio que a página já atualiza a cada minuto; pt/en ("agora há pouco", "há 12 min", "há 3 h", "há 2 dias"; "just now", "12 min ago", …).
- Equalizador animado só no "tocando agora"; parado com `prefers-reduced-motion`.
- Link discreto "ver no ListenBrainz" para `https://listenbrainz.org/user/ArthurEstevaum/` (perfil público).
- Acessibilidade: o bloco ao vivo é um `aria-live="polite"`; o equalizador é `aria-hidden`.

## Decisões deixadas ao implementador
Nomes internos, estrutura do estado, CSS exato do equalizador, formato dos logs.
