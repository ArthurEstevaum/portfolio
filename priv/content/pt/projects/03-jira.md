%{
  id: "jira",
  title: "Issues no Jira com LLM",
  status: "desafio Stefanini",
  tags: ["Java", "Spring Boot", "Spring AI", "OpenFeign", "Angular"],
  note: "em dupla",
  links: [
    %{label: "Ver no GitHub", url: "https://github.com/mxs2/stefanini-challenge"}
  ],
  order: 3
}
---
Um acelerador para times que recebem muita documentação: você envia um PDF, TXT ou DOCX, um LLM lê o conteúdo e sugere título, resumo e tipo da issue, e a aplicação cria a issue pela API do Jira com o arquivo original anexado. Feito com [Matheus Xavier](https://github.com/mxs2). Fiquei com a base do projeto, a autenticação e as duas integrações, com Spring AI e OpenFeign: a análise do texto pelo LLM e o cliente da API do Jira.
