// Cena 3D da estante: gravura estilizada (toon de 3 tons + contorno em tinta),
// não fotorrealista. Só é importada sob demanda pelo hook Bookshelf3D.
// Renderiza apenas quando algo muda: não há loop contínuo. Três prateleiras
// empilhadas (uma por categoria, de cima para baixo), cada uma com plaquinha.
import {
  AmbientLight,
  BackSide,
  BoxGeometry,
  CanvasTexture,
  DataTexture,
  DirectionalLight,
  Group,
  Mesh,
  MeshBasicMaterial,
  MeshToonMaterial,
  NearestFilter,
  PerspectiveCamera,
  Raycaster,
  RedFormat,
  SRGBColorSpace,
  Scene,
  Vector2,
  WebGLRenderer,
} from "three"

const INK = "#2A2119"
const PAGES = "#EDE3CC"
const WOOD = {case: "#4A3122", back: "#2B1C14", board: "#5C3E2B"}
const BAND = "#C9A458"
const BRASS = "#C9A458"

// px do artboard 2D → unidades da cena
const S = 0.01
const GAP = 3 * S
const PAD = 26 * S
const TIER_H = 232 * S
const MIN_INNER_W = 3.4
const PLATE_H = 0.22
const PLATE_D = 0.02
const DEPTH = 1
const BOOK_DEPTH = 0.7 * DEPTH
const WALL = 0.16
const OUTLINE = 0.018

const FOV = 30
const HOVER = 0.15 * BOOK_DEPTH
const PICK = 0.7 * BOOK_DEPTH
const TWEEN_MS = 300
const TEX_SCALE = 4

const easeOutCubic = t => 1 - Math.pow(1 - t, 3)

// `shelves`: [{category, label, books}] na ordem de cima para baixo.
export function createScene(container, shelves, {onPick, onHover} = {}) {
  const disposables = new Set()
  const track = x => (disposables.add(x), x)

  const renderer = new WebGLRenderer({antialias: true, alpha: true})
  renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2))
  renderer.setClearColor(0x000000, 0)
  renderer.outputColorSpace = SRGBColorSpace
  const canvas = renderer.domElement
  canvas.setAttribute("aria-hidden", "true")
  container.append(canvas)

  const scene = new Scene()
  scene.add(new AmbientLight("#F6E2C4", 1.4))
  const sun = new DirectionalLight("#FFE6C2", 2.2)
  sun.position.set(-2, 4, 5)
  scene.add(sun)

  // Gradiente de 3 tons para o toon
  const gradientMap = track(new DataTexture(new Uint8Array([90, 175, 255]), 3, 1, RedFormat))
  gradientMap.minFilter = gradientMap.magFilter = NearestFilter
  gradientMap.generateMipmaps = false
  gradientMap.needsUpdate = true

  const toon = opts => track(new MeshToonMaterial({gradientMap, ...opts}))
  const outlineMat = track(new MeshBasicMaterial({color: INK, side: BackSide}))

  // Caixa com contorno: cópia em BackSide, escalada para engrossar OUTLINE por lado
  function box(w, h, d, material) {
    const geometry = track(new BoxGeometry(w, h, d))
    const mesh = new Mesh(geometry, material)
    const outline = new Mesh(geometry, outlineMat)
    outline.scale.set((w + 2 * OUTLINE) / w, (h + 2 * OUTLINE) / h, (d + 2 * OUTLINE) / d)
    mesh.add(outline)
    return mesh
  }

  // Estante ---------------------------------------------------------------
  // Tábuas horizontais (uma sob cada prateleira + topo), laterais e fundo
  // compartilhados. Prateleira i (de cima) tem a base em baseY(i).
  const rowW = list => list.reduce((sum, b) => sum + b.width * S, 0) + GAP * Math.max(list.length - 1, 0)
  const tiers = shelves.length
  const innerW = Math.max(MIN_INNER_W, ...shelves.map(sh => rowW(sh.books) + 2 * PAD))
  const outerW = innerW + 2 * WALL
  const innerTop = tiers * TIER_H + (tiers - 1) * WALL
  const outerH = innerTop + 2 * WALL
  const baseY = i => (tiers - 1 - i) * (TIER_H + WALL)

  const shelf = new Group()
  const caseMat = toon({color: WOOD.case})
  const boardMat = toon({color: WOOD.board})
  const plateMat = toon({color: BRASS})
  for (let i = 0; i < tiers; i++) {
    const board = box(innerW, WALL, DEPTH, boardMat)
    board.position.set(0, baseY(i) - WALL / 2, 0)
    shelf.add(board)
  }
  const top = box(outerW, WALL, DEPTH, caseMat)
  top.position.set(0, innerTop + WALL / 2, 0)
  const left = box(WALL, outerH - WALL, DEPTH, caseMat)
  left.position.set(-(innerW + WALL) / 2, (innerTop - WALL) / 2, 0)
  const right = box(WALL, outerH - WALL, DEPTH, caseMat)
  right.position.set((innerW + WALL) / 2, (innerTop - WALL) / 2, 0)
  const back = box(innerW, innerTop, 0.05, toon({color: WOOD.back}))
  back.position.set(0, innerTop / 2, -DEPTH / 2 + 0.025)
  shelf.add(top, left, right, back)
  scene.add(shelf)

  // Plaquinha de latão na frente da tábua de cada prateleira
  shelves.forEach((sh, i) => {
    if (!sh.label) return
    const texture = track(new CanvasTexture(drawPlate(sh.label)))
    texture.colorSpace = SRGBColorSpace
    texture.anisotropy = renderer.capabilities.getMaxAnisotropy()
    const {width, height} = texture.image
    const w = (PLATE_H * width) / height
    const face = toon({map: texture})
    // faces: +x, -x, +y, -y, +z (frente), -z
    const plate = box(w, PLATE_H, PLATE_D, [plateMat, plateMat, plateMat, plateMat, face, plateMat])
    plate.position.set(0, baseY(i) - WALL / 2, DEPTH / 2 + PLATE_D / 2 + OUTLINE)
    scene.add(plate)
  })

  // Livros ------------------------------------------------------------------
  const pagesMat = toon({color: PAGES})
  const restZ = -DEPTH / 2 + 0.05 + BOOK_DEPTH / 2
  const items = []
  shelves.forEach((sh, i) => {
    let x = -rowW(sh.books) / 2
    for (const book of sh.books) {
      const w = book.width * S
      const h = book.height * S
      const sideMat = toon({color: book.color})
      const spine = track(new CanvasTexture(drawSpine(book)))
      spine.colorSpace = SRGBColorSpace
      spine.anisotropy = renderer.capabilities.getMaxAnisotropy()
      const spineMat = toon({map: spine})
      // faces: +x, -x, +y, -y, +z (lombada), -z
      const mesh = box(w, h, BOOK_DEPTH, [sideMat, sideMat, pagesMat, pagesMat, spineMat, sideMat])
      mesh.position.set(x + w / 2, baseY(i) + h / 2, restZ)
      mesh.userData.id = book.id
      scene.add(mesh)
      items.push({id: book.id, mesh, offset: 0, from: 0, to: 0, t0: 0, active: false})
      x += w + GAP
    }
  })

  const camera = new PerspectiveCamera(FOV, 1, 0.1, 100)
  const center = {y: innerTop / 2, z: 0}

  function fit(width, height) {
    camera.aspect = width / height
    const tan = Math.tan((FOV * Math.PI) / 360)
    const margin = 1.12
    const distH = ((outerH / 2) * margin) / tan
    const distW = ((outerW / 2) * margin) / (tan * camera.aspect)
    const dist = Math.max(distH, distW) + DEPTH / 2 + PICK
    camera.position.set(0, center.y + dist * 0.08, dist)
    camera.lookAt(0, center.y, center.z)
    camera.updateProjectionMatrix()
  }

  // Estado + tween ----------------------------------------------------------
  let picked = null
  let hovered = null
  let focused = null
  let frame = null

  function retarget() {
    const now = performance.now()
    for (const it of items) {
      const to = it.id === picked ? PICK : it.id === hovered || it.id === focused ? HOVER : 0
      if (to === it.to) continue
      Object.assign(it, {from: it.offset, to, t0: now, active: true})
    }
    invalidate()
  }

  function invalidate() {
    if (frame === null) frame = requestAnimationFrame(render)
  }

  function render(now) {
    frame = null
    let running = false
    for (const it of items) {
      if (!it.active) continue
      const p = Math.min(1, (now - it.t0) / TWEEN_MS)
      it.offset = it.from + (it.to - it.from) * easeOutCubic(p)
      it.mesh.position.z = restZ + it.offset
      if (p < 1) running = true
      else it.active = false
    }
    renderer.render(scene, camera)
    if (running) invalidate()
  }

  // Interação ---------------------------------------------------------------
  const raycaster = new Raycaster()
  const pointer = new Vector2()
  const meshes = items.map(it => it.mesh)

  function bookAt(event) {
    const rect = canvas.getBoundingClientRect()
    pointer.set(((event.clientX - rect.left) / rect.width) * 2 - 1, -((event.clientY - rect.top) / rect.height) * 2 + 1)
    raycaster.setFromCamera(pointer, camera)
    const [hit] = raycaster.intersectObjects(meshes, false)
    return hit ? hit.object.userData.id : null
  }

  function setHovered(id) {
    if (id === hovered) return
    hovered = id
    canvas.style.cursor = id ? "pointer" : ""
    onHover?.(id)
    retarget()
  }

  const onMove = event => setHovered(bookAt(event))
  const onLeave = () => setHovered(null)
  const onClick = event => {
    const id = bookAt(event)
    if (id) onPick?.(id)
  }
  canvas.addEventListener("pointermove", onMove)
  canvas.addEventListener("pointerleave", onLeave)
  canvas.addEventListener("click", onClick)

  const resizer = new ResizeObserver(() => {
    const {clientWidth: w, clientHeight: h} = container
    if (!w || !h) return
    renderer.setSize(w, h, false)
    fit(w, h)
    invalidate()
  })
  resizer.observe(container)

  return {
    setPicked(id) {
      picked = id || null
      retarget()
    },
    setFocused(id) {
      focused = id || null
      retarget()
    },
    destroy() {
      if (frame !== null) cancelAnimationFrame(frame)
      resizer.disconnect()
      canvas.removeEventListener("pointermove", onMove)
      canvas.removeEventListener("pointerleave", onLeave)
      canvas.removeEventListener("click", onClick)
      for (const d of disposables) d.dispose()
      renderer.dispose()
      canvas.remove()
    },
  }
}

// Plaquinha: latão com filete escuro e nome da prateleira em EB Garamond
function drawPlate(label) {
  const k = TEX_SCALE
  const size = 12.5 * k
  const font = `${size}px "EB Garamond", Georgia, serif`
  const canvas = document.createElement("canvas")
  let ctx = canvas.getContext("2d")
  ctx.font = font
  const text = label.toUpperCase()
  const spacing = 1.2 * k
  const textW = ctx.measureText(text).width + spacing * (text.length - 1)
  canvas.width = Math.ceil(textW + 20 * k)
  canvas.height = Math.round(18 * k)
  ctx = canvas.getContext("2d")

  ctx.fillStyle = BRASS
  ctx.fillRect(0, 0, canvas.width, canvas.height)
  ctx.strokeStyle = INK
  ctx.lineWidth = k
  ctx.strokeRect(2.5 * k, 2.5 * k, canvas.width - 5 * k, canvas.height - 5 * k)

  ctx.font = font
  ctx.fillStyle = INK
  ctx.textBaseline = "middle"
  let x = (canvas.width - textW) / 2
  for (const ch of text) {
    ctx.fillText(ch, x, canvas.height / 2 + 0.5 * k)
    x += ctx.measureText(ch).width + spacing
  }
  return canvas
}

// Lombada: fundo na cor do livro, filetes dourados e título vertical em EB Garamond
function drawSpine(book) {
  const k = TEX_SCALE
  const w = Math.round(book.width * k)
  const h = Math.round(book.height * k)
  const canvas = document.createElement("canvas")
  canvas.width = w
  canvas.height = h
  const ctx = canvas.getContext("2d")

  ctx.fillStyle = book.color
  ctx.fillRect(0, 0, w, h)

  ctx.strokeStyle = BAND
  ctx.lineWidth = k
  for (const y of [14 * k, 17 * k, h - 14 * k, h - 17 * k]) {
    ctx.beginPath()
    ctx.moveTo(0, y)
    ctx.lineTo(w, y)
    ctx.stroke()
  }

  const maxLen = h * 0.66
  let size = Math.min(15, book.width * 0.42) * k
  ctx.font = `${size}px "EB Garamond", Georgia, serif`
  const textW = ctx.measureText(book.title).width
  if (textW > maxLen) {
    size *= maxLen / textW
    ctx.font = `${size}px "EB Garamond", Georgia, serif`
  }
  ctx.fillStyle = book.text_color
  ctx.textAlign = "center"
  ctx.textBaseline = "middle"
  ctx.translate(w / 2, h / 2)
  ctx.rotate(-Math.PI / 2)
  ctx.fillText(book.title, 0, 0)
  return canvas
}
