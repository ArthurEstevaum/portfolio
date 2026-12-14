%{
  id: "beholder",
  title: "Beholder",
  status: "demo aberta",
  tags: ["Elixir", "Phoenix LiveView", "Oban", "PostgreSQL", ".NET"],
  note: "o maior até agora!",
  links: [
    %{label: "Conhecer o Beholder", url: "https://beholder.app.br"},
    %{label: "Ver a demo", url: "https://demo.beholder.app.br"}
  ],
  order: 1
}
---
ERP para micro e pequeno varejo. Cuido da arquitetura: o serviço Elixir é a porta de entrada de tudo, os módulos conversam por eventos via Oban, o banco é multi-tenant em Postgres e um serviço .NET cuida do fiscal. Cerca de 100 mil linhas de Elixir. A landing tem um acesso de demonstração, sem cadastro.
