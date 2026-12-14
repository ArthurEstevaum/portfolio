%{
  id: "beholder",
  title: "Beholder",
  status: "beta em breve",
  tags: ["Elixir", "Phoenix LiveView", "Oban", "PostgreSQL", ".NET"],
  note: "o maior até agora!",
  order: 1
}
---
ERP para micro e pequeno varejo. Cuido da arquitetura: o serviço Elixir é a porta de entrada de tudo, os módulos conversam por eventos via Oban, o banco é multi-tenant em Postgres e um serviço .NET cuida do fiscal. Cerca de 100 mil linhas de Elixir.
