# Notes: ASSISTANT__ValeVisionGalleryFilters__Researcher

## 10-Dec-2026 12:07, M1 (map)

- Done: filter UI found. Panel = 02__Src__AppModules\10__Feature__ProjectGallery\Na__Feature__ProjectGallery__FilterPanel.jsx:37-105; selects = __FilterControls.jsx:34-97 and __SortControls.jsx:26-60; state = __Main.jsx:76-82,147-171,208-213; CSS = Na__CoreUi__Styles__App__.css:398-515 and 1997-2049.
- Checked: there is NO nested accordion, no chips, no counts, no clear all, no outside click or Escape. It is a funnel button whose label collapses while a drawer of native selects slides open sideways (max-width 0.3s, opacity 0.25s).
- Next: the report, with a port guide that keeps that motion and marks the nested groups and chips as new design.

## 10-Dec-2026 12:09, M2 (report)

- Done: report written (Na__ComponentEditorTools__Research__ValeVisionGalleryFilters__.md), with excerpts, a NEW nested-panel proposal (CSS + plain JS), demo page and screenshot in Research__Scratch\.
- Checked: demo in headless Edge; real drawer opens, nested proposal shows Category > Fixtures expanded with chips; computed style confirms ValeVision's control borders never render (--Vale_BorderMedium undefined). Not tested: SketchUp HtmlDialog, close animation by eye, Escape, outside click.
- Next: nothing; available for questions. Board P1 and P2 read.
