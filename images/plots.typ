#import "@preview/gribouille:0.10.0": *
#import "@preview/subpar:0.2.2": grid as sgrid

// ---- 视觉参数 -------------------------------------------------------------
#let _curve-colour = rgb("#3f90da")
#let _grid-colour = rgb("#cccccc")
#let _panel-width = 100pt
#let _panel-height = 50pt

// 曲线面板主题：theme-void 默认无轴、无网格；仅恢复左、下两条轴线、刻度与浅灰网格，
// 轴标题压为 0pt（不显示数据列名 x / y）。
#let _frame-theme = theme-void(
  axis-line: element-line(stroke: 0.5pt, colour: black),
  axis-ticks: element-tick(stroke: 0.4pt, colour: black, length: 2pt),
  axis-text: element-text(size: 6pt, colour: black),
  axis-title: element-text(size: 0pt),
  panel-grid: element-line(stroke: 0.4pt, colour: _grid-colour),
  panel-grid-minor: element-line(stroke: 0.4pt, colour: _grid-colour),
)

// ---- 刻度规划：复现 lilaq 在 50pt 高小图上的稀疏刻度 -----------------------
// 约 3 段的“整齐”步长。
#let _tick-values(lo, hi, target: 3) = {
  let raw = (hi - lo) / target
  let mag = 1.0
  while raw < 1.0 {
    raw *= 10
    mag /= 10
  }
  while raw >= 10.0 {
    raw /= 10
    mag *= 10
  }
  let m = if raw <= 1.2 { 1.0 } else if raw <= 3.0 { 2.0 } else if raw <= 6.0 { 5.0 } else { 10.0 }
  let step = m * mag
  let first = calc.ceil(lo / step - 1e-6) * step
  let out = ()
  let v = first
  while v <= hi + 1e-6 {
    out.push(calc.round(v, digits: 8))
    v += step
  }
  out
}

#let _fmt-tick(v) = if v == calc.round(v) { str(int(v)) } else { str(v) }

// 仅保留贴近顶边（距顶 < 5pt）的正值刻度作为带标签主刻度，其余正值刻度降为次网格线。
#let _tick-plan(lo, hi, height) = {
  let ticks = _tick-values(lo, hi)
  let major = ticks.filter(t => {
    t > 0 and t > lo and height - (t - lo) / (hi - lo) * height < 5pt
  })
  let minor = ticks.filter(t => t not in major and t > lo)
  (major: major, minor: minor)
}

// ---- 面板 -----------------------------------------------------------------
#let _curve-panel(
  x,
  y,
  lo,
  hi,
  plan,
  width: _panel-width,
  height: _panel-height,
) = plot(
  data: (x: x, y: y),
  mapping: aes(x: "x", y: "y"),
  layers: (geom-line(stroke: 0.8pt, colour: _curve-colour),),
  scales: scales(
    x: scale-continuous(
      limits: (x.at(0), x.at(-1)),
      expand: false,
      breaks: (),
      minor-breaks: (),
    ),
    y: scale-continuous(
      limits: (lo, hi),
      expand: false,
      breaks: plan.major,
      labels: plan.major.map(_fmt-tick),
      minor-breaks: plan.minor,
    ),
  ),
  coord: coord-cartesian(expand: false),
  theme: _frame-theme,
  width: width,
  height: height,
)

// 中间的被控对象方块：输入、输出箭头 + $h(x)$。
#let _block-panel(width: _panel-width, height: _panel-height) = plot(
  data: none,
  layers: (
    geom-rect(
      data: ((xmin: 0.3, xmax: 0.7, ymin: 0.3, ymax: 0.7),),
      mapping: aes(xmin: "xmin", xmax: "xmax", ymin: "ymin", ymax: "ymax"),
      fill: none,
      colour: black,
      stroke: 0.6pt,
    ),
    geom-segment(
      data: (
        (x: 0.1, y: 0.5, xend: 0.3, yend: 0.5),
        (x: 0.7, y: 0.5, xend: 0.9, yend: 0.5),
      ),
      mapping: aes(x: "x", y: "y", xend: "xend", yend: "yend"),
      stroke: 0.6pt,
      colour: black,
      arrow: arrow(length: 4pt, angle: 30deg),
    ),
    geom-typst(
      data: ((x: 0.5, y: 0.5),),
      mapping: aes(x: "x", y: "y"),
      label: $h(x)$,
      size: 10pt,
    ),
  ),
  scales: scales(
    x: scale-continuous(limits: (0, 1), expand: false, breaks: ()),
    y: scale-continuous(limits: (0, 1.1), expand: false, breaks: ()),
  ),
  coord: coord-cartesian(expand: false),
  theme: theme-void(),
  width: width,
  height: height,
)

// ---- 数据辅助（纯 Typst，不再依赖 lilaq） ----------------------------------
// 读取 CSV 文本为按列组织的浮点数组，忽略空行与以 `#` 开头的注释行。
#let load-txt(data, delimiter: ",") = {
  let rows = data.split("\n").map(row => row.trim()).filter(row => row != "" and not row.starts-with("#"))
  if rows.len() == 0 { return () }
  let cells = rows.map(row => row.split(delimiter).map(cell => float(cell.trim())))
  let width = cells.first().len()
  assert(
    cells.all(row => row.len() == width),
    message: "CSV 各行的列数不一致",
  )
  array.zip(..cells)
}

// 向量与标量逐元素相乘。
#let vec-mul(a, c) = a.map(v => v * c)

// 两个等长向量逐元素相加（长度不等时报错）。
#let vec-add(a, b) = array.zip(a, b, exact: true).map(pair => pair.at(0) + pair.at(1))

// ---- 图 1/图 2 用的三面板线性性示意图 ---------------------------------------
#let trans-linear(
  x,
  y,
  y2,
  ylim-base,
  kind: image,
  supplement: "图",
  caption: none,
  width: 100pt,
  column: 60pt,
  gutter: 50pt,
) = {
  let lo = ylim-base.at(0)
  let top = ylim-base.at(-1)
  let hi = top + top / 10
  // 若上限退化（如末元素为 0），lilaq 会落进 (-1, 1) 的自动范围；
  // gribouille 的轴线固定在面板边缘，这里改取 (lo, lo + 1)，保持 x 轴落在 y = lo。
  if hi <= lo {
    hi = lo + 1
  }
  let height = width * .5
  let plan = _tick-plan(lo, hi, height)
  sgrid(
    _curve-panel(x, y, lo, hi, plan, width: width, height: height),
    _block-panel(width: width, height: height),
    _curve-panel(x, y2, lo, hi, plan, width: width, height: height),
    columns: (column,) * 3,
    gutter: gutter,
    kind: kind,
    supplement: supplement,
    caption: caption,
  )
  if caption == none { counter(figure.where(kind: "skip")).update(n => n - 1) }
}
