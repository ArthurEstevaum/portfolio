// Saudação decorativa que gira entre idiomas (Olá!/Hello!/Tere!/...).
// O servidor renderiza a primeira; aqui só trocamos o texto a cada intervalo.
// Sem rotação para quem pede movimento reduzido.
const splitInitial = (g) => g.startsWith("¡") ? [g.slice(0, 2), g.slice(2)] : [g.slice(0, 1), g.slice(1)]

export const Greeting = {
  mounted() {
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return

    const greetings = JSON.parse(this.el.dataset.greetings)
    const interval = parseInt(this.el.dataset.interval, 10)
    const initial = this.el.querySelector("[data-initial]")
    const rest = this.el.querySelector("[data-rest]")
    let i = parseInt(this.el.dataset.start, 10) || 0

    this.timer = setInterval(() => {
      i = (i + 1) % greetings.length
      const [a, b] = splitInitial(greetings[i])
      initial.textContent = a
      rest.textContent = b
    }, interval)
  },

  destroyed() {
    clearInterval(this.timer)
  },
}
