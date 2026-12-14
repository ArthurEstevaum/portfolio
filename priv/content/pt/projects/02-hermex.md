%{
  id: "hermex",
  title: "Hermex",
  status: "PoC",
  tags: ["Elixir", "criptografia pós-quântica", "Nix"],
  note: "o hash sozinho não basta",
  links: [
    %{label: "Ver no GitHub", url: "https://github.com/ArthurEstevaum/hermex"}
  ],
  order: 2
}
---
Prova de autenticidade para áudio real. O Hermex grava o microfone em blocos, encadeia os blocos por hash e assina cada um com ML-DSA, uma assinatura pós-quântica. Dá para verificar a gravação inteira ou só um trecho recortado dela, e o comando `attack` mostra na prática o que a assinatura pega e o hash sozinho deixa passar. Functional core, imperative shell.
