%{
  id: "jira",
  title: "Jira issues with an LLM",
  status: "Stefanini challenge",
  tags: ["Java", "Spring Boot", "Spring AI", "Angular"],
  note: "built as a pair",
  links: [
    %{label: "See it on GitHub", url: "https://github.com/mxs2/stefanini-challenge"}
  ],
  order: 3
}
---
An accelerator for teams buried in documents: you upload a PDF, TXT or DOCX, an LLM reads it and suggests a title, a summary and an issue type, and the app creates the issue through the Jira API with the original file attached. Built with Matheus Xavier; I took the project base and authentication.
