when not defined(silkyTesting):
  {.error: "Use Silky's headless window for these tests.".}

import
  std/[importutils, math, tables],
  bumpy, silky, vmath,
  fluffy/timelines,
  ../src/fluffy {.all.}

echo "Testing timeline nesting."

let
  outer = TraceSpan(start: 0.0, finish: 10.0)
  tiny = TraceSpan(start: 1.0, finish: 2.0)
  partialOverlap = TraceSpan(start: 1.999, finish: 6.0)
  inner = TraceSpan(start: 1.1, finish: 1.9)

doAssert outer.contains(tiny)
doAssert tiny.contains(inner)
doAssert not tiny.contains(partialOverlap)

var parents: seq[TraceSpan]

doAssert parents.nestingDepth(outer) == 0
parents.add(outer)

doAssert parents.nestingDepth(tiny) == 1
parents.add(tiny)

doAssert parents.nestingDepth(partialOverlap) == 1
parents.add(partialOverlap)

parents.setLen(0)

doAssert parents.nestingDepth(outer) == 0
parents.add(outer)

doAssert parents.nestingDepth(tiny) == 1
parents.add(tiny)

doAssert parents.nestingDepth(inner) == 2

echo "Timeline nesting OK."

echo "Testing SVG theme zoom."
privateAccess(Area)

proc zoom(key: Button) =
  ## Exercise the viewer callback with a keyboard shortcut.
  window.pressButton(key)
  window.pumpFrame(sk)
  window.releaseButton(key)

block:
  let original = sk.builder
  window.pressButton(KeyLeftControl)
  for i in 1 .. 3:
    zoom(KeyMinus)

  var previousHeight = 0.0'f
  for step in 1 .. 16:
    if step > 1:
      zoom(KeyEqual)
    let
      scale = step.float32 / 4
      current = sk.builder
    doAssert sk.uiScale == scale
    doAssert not current.needsRebuild(scale)
    doAssert current.size == round(original.size.float32 * scale).int
    doAssert abs(rootArea.rect.w * scale - window.size.x.float32) < 0.001
    doAssert abs(rootArea.rect.h * scale - window.size.y.float32) < 0.001

    for name in [
      "panel.header.9patch", "panel.tab.9patch", "panel.tab.hover.9patch",
      "panel.tab.selected.9patch", "frame.9patch", "tooltip.9patch", "resize"
    ]:
      let
        sprite = current.atlas.entries[name]
        size = original.atlas.entries[name].logicalSize
      doAssert sprite.rasterScale == scale
      doAssert sprite.logicalSize == size
      doAssert sprite.width == round(size.x * scale).int
      doAssert sprite.height == round(size.y * scale).int

    for name in ["H1", "Default"]:
      let
        font = current.atlas.fonts[name]
        base = original.atlas.fonts[name]
        glyph = font.entries["H"][0]
        height = glyph.boundsHeight * scale
      doAssert font.rasterScale == scale
      doAssert font.lineHeight == base.lineHeight
      doAssert glyph.advance == base.entries["H"][0].advance
      doAssert abs(round(height) - height) < 0.001
      if name == "Default":
        doAssert height > previousHeight
        previousHeight = height

    let
      left = rect(1.5, 3.1, 10.2, 5).snapToPixels(scale)
      right = rect(11.7, 3.1, 0.01, 5).snapToPixels(scale)
    doAssert abs(left.x + left.w - right.x) < 0.001
    doAssert abs(right.w * scale - 1) < 0.001

  window.releaseButton(KeyLeftControl)

echo "Testing scaled input."

block:
  let current = sk.builder
  window.moveMouse(600, 560)
  window.pressButton(MouseLeft)
  window.pumpFrame(sk)
  doAssert current == sk.builder
  doAssert dragArea == rootArea
  window.moveMouse(600, 400)
  window.pumpFrame(sk)
  doAssert rootArea.split == 0.5
  window.releaseButton(MouseLeft)
  window.pumpFrame(sk)
  doAssert dragArea == nil

  # A clipped table header must not react to clicks in the memory panel.
  window.moveMouse(700, 620)
  window.pressButton(MouseLeft)
  window.pumpFrame(sk)
  window.releaseButton(MouseLeft)
  doAssert tableSortColumn == ""
  window.moveMouse(80, 620)
  window.pressButton(MouseLeft)
  window.pumpFrame(sk)
  window.releaseButton(MouseLeft)
  doAssert tableSortColumn == "name"

  # Timeline zoom remains centered on the cursor at 4x.
  window.moveMouse(600, 300)
  window.scrollDelta = vec2(0, 1)
  window.pumpFrame(sk)
  doAssert abs(timelineZoom - 1.1) < 0.001
  doAssert abs(timelinePanOffset + 0.05) < 0.001

  window.pressButton(KeyLeftSuper)
  zoom(KeyMinus)
  window.releaseButton(KeyLeftSuper)
  doAssert sk.uiScale == 3.75

echo "SVG theme zoom and input OK."
