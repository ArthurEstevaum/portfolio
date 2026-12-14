// Circula à mão a palavra `data-word` dentro do elemento (ex.: "Elixir" no
// título). O servidor manda o texto puro; o traço é só decoração no cliente.
const SVG_NS = "http://www.w3.org/2000/svg"

export const Ring = {
  mounted() {
    const word = this.el.dataset.word
    const walker = document.createTreeWalker(this.el, NodeFilter.SHOW_TEXT)
    let node
    while ((node = walker.nextNode())) {
      const at = node.data.indexOf(word)
      if (at === -1) continue

      const target = node.splitText(at)
      target.splitText(word.length)

      const span = document.createElement("span")
      span.className = "ringed"
      target.replaceWith(span)
      span.append(target)

      const svg = document.createElementNS(SVG_NS, "svg")
      svg.setAttribute("viewBox", "0 0 120 58")
      svg.setAttribute("preserveAspectRatio", "none")
      svg.setAttribute("aria-hidden", "true")
      const path = document.createElementNS(SVG_NS, "path")
      path.setAttribute("d", "M14 30 C 8 12, 60 4, 100 10 C 122 14, 120 40, 96 48 C 66 56, 18 52, 8 38 C 2 28, 12 18, 30 14")
      svg.append(path)
      span.append(svg)
      return
    }
  },
}
