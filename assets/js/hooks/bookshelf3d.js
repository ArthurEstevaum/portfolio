// Enriquece a estante 2D (renderizada no servidor) com a cena 3D. Three.js só
// é baixado quando a estante se aproxima da viewport, e nunca em aparelhos
// fracos, telas estreitas ou com prefers-reduced-motion: aí fica o 2D.

function supportsWebGL() {
  try {
    return !!document.createElement("canvas").getContext("webgl2")
  } catch {
    return false
  }
}

export const Bookshelf3D = {
  mounted() {
    if (
      !supportsWebGL() ||
      matchMedia("(prefers-reduced-motion: reduce)").matches ||
      innerWidth < 640 ||
      (navigator.hardwareConcurrency ?? 4) < 4
    ) return

    this.observer = new IntersectionObserver(
      entries => {
        if (!entries.some(e => e.isIntersecting)) return
        this.observer.disconnect()
        this.observer = null
        this.load()
      },
      {rootMargin: "400px"},
    )
    this.observer.observe(this.el)
  },

  async load() {
    const [{createScene}] = await Promise.all([
      import("../bookshelf/scene.js"),
      document.fonts.load('20px "EB Garamond"').catch(() => {}),
    ])
    if (this.gone) return

    const books = JSON.parse(this.el.dataset.books)
    const byId = new Map(books.map(b => [b.id, b]))
    const container = this.el.querySelector("#estante-3d")
    // Prateleiras na ordem e com as etiquetas (já traduzidas) do 2D
    const shelves = [...this.el.querySelectorAll("[data-shelf]")].map(group => ({
      category: group.dataset.shelf,
      label: group.getAttribute("aria-label"),
      books: books.filter(b => b.category === group.dataset.shelf),
    }))

    this.scene = createScene(container, shelves, {
      onPick: id => this.pushEvent("pick_book", {id}),
      onHover: id => {
        const b = byId.get(id)
        container.title = b ? `${b.title}, ${b.author}` : ""
      },
    })
    this.scene.setPicked(this.el.dataset.picked || null)

    // Botões 2D seguem focáveis (sr-only): o foco destaca o livro na cena.
    this.onFocus = e => this.scene.setFocused(e.target.dataset?.bookId || null)
    this.onBlur = () => this.scene.setFocused(null)
    this.el.addEventListener("focusin", this.onFocus)
    this.el.addEventListener("focusout", this.onBlur)

    this.js().addClass(this.el, "is-3d")
  },

  updated() {
    this.scene?.setPicked(this.el.dataset.picked || null)
  },

  destroyed() {
    this.gone = true
    this.observer?.disconnect()
    this.scene?.destroy()
  },
}
