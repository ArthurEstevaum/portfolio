%{
  id: "beholder",
  title: "Beholder",
  status: "beta coming soon",
  tags: ["Elixir", "Phoenix LiveView", "Oban", "PostgreSQL", ".NET"],
  note: "my biggest one yet!",
  order: 1
}
---
An ERP for micro and small retail. I look after the architecture: the Elixir service is the front door to everything, modules talk through events via Oban, the database is multi-tenant Postgres, and a .NET service handles tax compliance. Around 100 thousand lines of Elixir.
