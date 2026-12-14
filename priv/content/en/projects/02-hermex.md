%{
  id: "hermex",
  title: "Hermex",
  status: "PoC",
  tags: ["Elixir", "post-quantum cryptography", "Nix"],
  note: "a hash alone isn't enough",
  links: [
    %{label: "See it on GitHub", url: "https://github.com/ArthurEstevaum/hermex"}
  ],
  order: 2
}
---
Proof of authenticity for real audio. Hermex records the microphone in blocks, chains the blocks by hash and signs each one with ML-DSA, a post-quantum signature. You can verify the whole recording or just a clip cut from it, and the `attack` command shows in practice what the signature catches and a hash alone lets through. Functional core, imperative shell.
