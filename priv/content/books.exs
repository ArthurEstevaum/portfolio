# Lista da estante, em três prateleiras: `category` é :poetry, :prose ou
# :technical (ordem de cima para baixo). A ordem do arquivo é a ordem na
# prateleira. `status` por idioma; idioma ausente cai em "en", depois "pt".
read = %{"pt" => "lido", "en" => "read"}
reading = %{"pt" => "lendo agora", "en" => "reading now"}

[
  # Poesia
  %{
    id: "vinicius",
    category: :poetry,
    title: "Forma e Exegese",
    author: "Vinicius de Moraes",
    height: 158,
    width: 34,
    color: "#7A2E25",
    text_color: "#E3C77E",
    status: read
  },
  %{
    id: "coulon",
    category: :poetry,
    title: "Les Ronces",
    author: "Cécile Coulon",
    height: 172,
    width: 30,
    color: "#1C2B45",
    text_color: "#F4EDE0",
    status: read
  },
  %{
    id: "alvares",
    category: :poetry,
    title: "Lira dos Vinte Anos",
    author: "Álvares de Azevedo",
    height: 184,
    width: 38,
    color: "#3A2418",
    text_color: "#E3C77E",
    status: read
  },
  %{
    id: "musset",
    category: :poetry,
    title: "Confissão de um Filho do Século",
    author: "Alfred de Musset",
    height: 198,
    width: 44,
    color: "#6B4A2A",
    text_color: "#F4EDE0",
    status: reading
  },
  # Prosa
  %{
    id: "mosq",
    category: :prose,
    title: "Os Três Mosqueteiros",
    author: "Alexandre Dumas",
    height: 188,
    width: 44,
    color: "#5A1F1B",
    text_color: "#E3C77E",
    status: read
  },
  %{
    id: "verne",
    category: :prose,
    title: "Voyage au centre de la Terre",
    author: "Júlio Verne",
    height: 176,
    width: 40,
    color: "#1F3A2E",
    text_color: "#E3C77E",
    status: %{"pt" => "lendo agora, em francês", "en" => "reading now, in French"}
  },
  %{
    id: "volta",
    category: :prose,
    title: "A Volta ao Mundo em 80 Dias",
    author: "Júlio Verne",
    height: 164,
    width: 36,
    color: "#24304F",
    text_color: "#F4EDE0",
    status: read
  },
  %{
    id: "vinte",
    category: :prose,
    title: "Vinte Mil Léguas Submarinas",
    author: "Júlio Verne",
    height: 194,
    width: 46,
    color: "#2C4A36",
    text_color: "#E3C77E",
    status: read
  },
  # Técnicos
  %{
    id: "eia",
    category: :technical,
    title: "Elixir in Action",
    author: "Saša Jurić",
    height: 200,
    width: 48,
    color: "#5B2F7A",
    text_color: "#E3C77E",
    status: reading
  },
  %{
    id: "clean-code",
    category: :technical,
    title: "Clean Code",
    author: "Robert C. Martin",
    height: 180,
    width: 36,
    color: "#4A2F1E",
    text_color: "#F4EDE0",
    status: read
  },
  %{
    id: "pragmatic",
    category: :technical,
    title: "The Pragmatic Programmer",
    author: "Andrew Hunt & David Thomas",
    height: 205,
    width: 50,
    color: "#1C2B45",
    text_color: "#E3C77E",
    status: read
  }
]
