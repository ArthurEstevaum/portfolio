%{
  id: "jira",
  title: "Issues no Jira com LLM",
  status: "desafio Stefanini",
  tags: ["Java", "Spring Boot", "Spring AI", "Angular"],
  note: "em dupla",
  links: [
    %{label: "Ver no GitHub", url: "https://github.com/mxs2/stefanini-challenge"}
  ],
  order: 3
}
---
Um acelerador para times que recebem muita documentação: você envia um PDF, TXT ou DOCX, um LLM lê o conteúdo e sugere título, resumo e tipo da issue, e a aplicação cria a issue pela API do Jira com o arquivo original anexado. Feito com Matheus Xavier; fiquei com a base do projeto e a autenticação.
