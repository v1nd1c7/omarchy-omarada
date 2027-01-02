// Omarada — Open Window 64 store helpers. The panel owns the live chart;
// this file parses, maps the 9x9 grid, and returns new objects so QML
// bindings refresh.

var PILLAR_COUNT = 8
var ACTIONS_PER = 8
var GRID = 9

// Clockwise from north. Each pillar sits on the center ring and owns an
// outer 3x3 whose center cell echoes the pillar title; the other eight
// cells are daily actions.
var PILLARS = [
  { id: 0, key: "n", row: 3, col: 4, blockR: 0, blockC: 1 },
  { id: 1, key: "ne", row: 3, col: 5, blockR: 0, blockC: 2 },
  { id: 2, key: "e", row: 4, col: 5, blockR: 1, blockC: 2 },
  { id: 3, key: "se", row: 5, col: 5, blockR: 2, blockC: 2 },
  { id: 4, key: "s", row: 5, col: 4, blockR: 2, blockC: 1 },
  { id: 5, key: "sw", row: 5, col: 3, blockR: 2, blockC: 0 },
  { id: 6, key: "w", row: 4, col: 3, blockR: 1, blockC: 0 },
  { id: 7, key: "nw", row: 3, col: 3, blockR: 0, blockC: 0 }
]

// Action offsets inside a 3x3, skipping the center (echo) cell.
var ACTION_OFFSETS = [
  [0, 0], [0, 1], [0, 2],
  [1, 0],         [1, 2],
  [2, 0], [2, 1], [2, 2]
]

var DEFAULT_PILLAR_KEYS = [
  "pillar.n", "pillar.ne", "pillar.e", "pillar.se",
  "pillar.s", "pillar.sw", "pillar.w", "pillar.nw"
]

// Cyber-minimal hues per pillar — steel / violet / rose / amber / gold /
// terracotta / cyan / purple. Deliberately no matrix green.
var PILLAR_HEX = [
  "#5B9FD4",
  "#8B6BC9",
  "#C45B8A",
  "#D4784A",
  "#C9A227",
  "#E06B5C",
  "#4A9BB8",
  "#9B6BB8"
]

var MAIN_HEX = "#6EC8FF"

function trim(value) {
  return String(value || "").replace(/^\s+|\s+$/g, "")
}

function clampText(value, max) {
  var text = String(value || "")
  if (text.length > max) return text.slice(0, max)
  return text
}

function todayKey(date) {
  var d = date || new Date()
  var y = d.getFullYear()
  var m = d.getMonth() + 1
  var day = d.getDate()
  return y + "-" + (m < 10 ? "0" : "") + m + "-" + (day < 10 ? "0" : "") + day
}

function actionKey(pillarId, actionIndex) {
  return "p" + pillarId + "a" + actionIndex
}

function emptyActions() {
  var actions = []
  for (var i = 0; i < ACTIONS_PER; i++) actions.push("")
  return actions
}

function emptyPillars() {
  var pillars = []
  for (var i = 0; i < PILLAR_COUNT; i++) {
    pillars.push({ id: i, title: "", actions: emptyActions() })
  }
  return pillars
}

function emptyChart() {
  return {
    version: 1,
    mainGoal: "",
    pillars: emptyPillars(),
    checks: {}
  }
}

function normalizePillar(raw, index) {
  var title = clampText(raw && raw.title, 120)
  var actions = emptyActions()
  var src = raw && raw.actions ? raw.actions : []
  for (var i = 0; i < ACTIONS_PER; i++) {
    actions[i] = clampText(src[i], 160)
  }
  return { id: index, title: title, actions: actions }
}

function normalizeChecks(raw) {
  var checks = {}
  if (!raw || typeof raw !== "object") return checks
  var dates = Object.keys(raw)
  dates.sort()
  if (dates.length > 400) dates = dates.slice(dates.length - 400)
  for (var d = 0; d < dates.length; d++) {
    var day = dates[d]
    if (!/^\d{4}-\d{2}-\d{2}$/.test(day)) continue
    var bag = raw[day]
    if (!bag || typeof bag !== "object") continue
    var next = {}
    var keys = Object.keys(bag)
    for (var i = 0; i < keys.length && i < 64; i++) {
      var key = keys[i]
      if (!/^p[0-7]a[0-7]$/.test(key)) continue
      if (bag[key]) next[key] = true
    }
    checks[day] = next
  }
  return checks
}

function normalizeChart(raw) {
  var chart = emptyChart()
  if (!raw || typeof raw !== "object") return chart
  chart.mainGoal = clampText(raw.mainGoal, 200)
  var pillars = raw.pillars || []
  for (var i = 0; i < PILLAR_COUNT; i++) {
    chart.pillars[i] = normalizePillar(pillars[i], i)
  }
  chart.checks = normalizeChecks(raw.checks)
  return chart
}

function parseStoreResult(text) {
  var trimmed = trim(text)
  if (!trimmed) {
    return { ok: false, chart: null, error: "empty" }
  }
  var parsed
  try {
    parsed = JSON.parse(trimmed)
  } catch (e) {
    return { ok: false, chart: null, error: "parse" }
  }
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
    return { ok: false, chart: null, error: "schema" }
  }
  if (parsed.mainGoal !== undefined && typeof parsed.mainGoal !== "string") {
    return { ok: false, chart: null, error: "schema" }
  }
  if (parsed.pillars !== undefined && !Array.isArray(parsed.pillars)) {
    return { ok: false, chart: null, error: "schema" }
  }
  if (parsed.checks !== undefined && (!parsed.checks || typeof parsed.checks !== "object" || Array.isArray(parsed.checks))) {
    return { ok: false, chart: null, error: "schema" }
  }
  return { ok: true, chart: normalizeChart(parsed), error: "" }
}

function parseStore(text) {
  var result = parseStoreResult(text)
  return result.ok ? result.chart : null
}

function serialize(chart) {
  return JSON.stringify(normalizeChart(chart), null, 2) + "\n"
}

function dayChecks(chart, day) {
  var bag = chart && chart.checks ? chart.checks[day] : null
  return bag && typeof bag === "object" ? bag : {}
}

function isChecked(chart, day, pillarId, actionIndex) {
  var bag = dayChecks(chart, day)
  return !!bag[actionKey(pillarId, actionIndex)]
}

function checkedCount(chart, day) {
  var bag = dayChecks(chart, day)
  var n = 0
  for (var p = 0; p < PILLAR_COUNT; p++) {
    for (var a = 0; a < ACTIONS_PER; a++) {
      if (bag[actionKey(p, a)]) n++
    }
  }
  return n
}

function toggleCheck(chart, day, pillarId, actionIndex) {
  var next = normalizeChart(chart)
  if (!next.checks[day]) next.checks[day] = {}
  var key = actionKey(pillarId, actionIndex)
  var bag = {}
  var src = next.checks[day]
  for (var k in src) bag[k] = src[k]
  if (bag[key]) delete bag[key]
  else bag[key] = true
  next.checks[day] = bag
  return next
}

function setMainGoal(chart, text) {
  var next = normalizeChart(chart)
  next.mainGoal = clampText(text, 200)
  return next
}

function setPillarTitle(chart, pillarId, text) {
  var next = normalizeChart(chart)
  if (pillarId < 0 || pillarId >= PILLAR_COUNT) return next
  next.pillars[pillarId].title = clampText(text, 120)
  return next
}

function setActionText(chart, pillarId, actionIndex, text) {
  var next = normalizeChart(chart)
  if (pillarId < 0 || pillarId >= PILLAR_COUNT) return next
  if (actionIndex < 0 || actionIndex >= ACTIONS_PER) return next
  next.pillars[pillarId].actions[actionIndex] = clampText(text, 160)
  return next
}

function pillarAt(row, col) {
  for (var i = 0; i < PILLARS.length; i++) {
    if (PILLARS[i].row === row && PILLARS[i].col === col) return PILLARS[i]
  }
  return null
}

function actionAt(row, col) {
  for (var i = 0; i < PILLARS.length; i++) {
    var p = PILLARS[i]
    var baseR = p.blockR * 3
    var baseC = p.blockC * 3
    if (row < baseR || row >= baseR + 3 || col < baseC || col >= baseC + 3) continue
    var lr = row - baseR
    var lc = col - baseC
    if (lr === 1 && lc === 1) {
      return { kind: "echo", pillarId: p.id, meta: p }
    }
    for (var a = 0; a < ACTION_OFFSETS.length; a++) {
      if (ACTION_OFFSETS[a][0] === lr && ACTION_OFFSETS[a][1] === lc) {
        return { kind: "action", pillarId: p.id, actionIndex: a, meta: p }
      }
    }
  }
  return null
}

function cellInfo(row, col) {
  if (row < 0 || row >= GRID || col < 0 || col >= GRID) return null
  if (row === 4 && col === 4) return { kind: "main", row: row, col: col }
  var pillar = pillarAt(row, col)
  if (pillar) return { kind: "pillar", row: row, col: col, pillarId: pillar.id, meta: pillar }
  var action = actionAt(row, col)
  if (action) {
    action.row = row
    action.col = col
    return action
  }
  return { kind: "empty", row: row, col: col }
}

function cellLabel(chart, info, day) {
  if (!info) return ""
  if (info.kind === "main") return chart.mainGoal || ""
  if (info.kind === "pillar" || info.kind === "echo") {
    var pillar = chart.pillars[info.pillarId]
    return pillar ? pillar.title : ""
  }
  if (info.kind === "action") {
    var p = chart.pillars[info.pillarId]
    return p ? p.actions[info.actionIndex] : ""
  }
  return ""
}

function tintFor(info) {
  if (!info) return MAIN_HEX
  if (info.kind === "main") return MAIN_HEX
  if (info.pillarId === undefined || info.pillarId < 0) return MAIN_HEX
  return PILLAR_HEX[info.pillarId] || MAIN_HEX
}

// Focus is NOT baked into the model — hover would rebuild all 81 cells
// on every move and kill the HoverHandler. Bind focused in QML instead.
function gridModel(chart, day) {
  var cells = []
  for (var r = 0; r < GRID; r++) {
    for (var c = 0; c < GRID; c++) {
      var info = cellInfo(r, c)
      var checked = info.kind === "action"
        ? isChecked(chart, day, info.pillarId, info.actionIndex)
        : false
      cells.push({
        row: r,
        col: c,
        kind: info.kind,
        pillarId: info.pillarId === undefined ? -1 : info.pillarId,
        actionIndex: info.actionIndex === undefined ? -1 : info.actionIndex,
        text: cellLabel(chart, info, day),
        checked: checked,
        tint: tintFor(info),
        index: r * GRID + c
      })
    }
  }
  return cells
}

function markdown(chart, day) {
  var c = normalizeChart(chart)
  var lines = []
  lines.push("# Omarada — Open Window 64")
  lines.push("")
  lines.push("## Main goal")
  lines.push(c.mainGoal || "_(empty)_")
  lines.push("")
  lines.push("## Daily checks (" + day + ")")
  lines.push("- Progress: " + checkedCount(c, day) + " / 64")
  lines.push("")
  for (var i = 0; i < PILLAR_COUNT; i++) {
    var pillar = c.pillars[i]
    var title = pillar.title || ("Pillar " + (i + 1))
    lines.push("## " + (i + 1) + ". " + title)
    for (var a = 0; a < ACTIONS_PER; a++) {
      var mark = isChecked(c, day, i, a) ? "x" : " "
      var text = pillar.actions[a] || ""
      lines.push("- [" + mark + "] " + text)
    }
    lines.push("")
  }
  return lines.join("\n")
}

function defaultPillarKey(index) {
  return DEFAULT_PILLAR_KEYS[index] || ("pillar." + index)
}
