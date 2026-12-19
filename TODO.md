# Dynamic Island — Build Plan

## Source of truth (behavior)
- `orbit-island/src/lib.rs` — pure state machine to mirror:
  - Notification queue ≤16, drop-oldest, priority (low/normal/high) preemption
  - Focus timer with pause/resume rebase; TimerDone fires once at High priority
  - IslandView Collapsed/Expanded; expand/collapse/toggle
  - NowPlaying (title/artist/cover/playing/volume/position/length)
  - SystemStats (battery percent + status charging/discharging/full)
  - DownloadTask / AirDrop progress (received/total bytes)
  - IslandMessage NDJSON envelope (v:1 request/response/event)

## Deliverable
- `dynamic-island/index.html` — single self-contained HTML/CSS/JS file (zero deps, opens directly)
- Premium Apple-inspired: deep black OLED island, glassmorphism, hairline border, subtle shadows/highlights, fully rounded pill
- Spring-based physics (stiffness/damping/mass) driving pill width/height/radius and content entrance — 60fps via requestAnimationFrame

## Required states (all functional)
1. Idle / collapsed pill (top center)
2. Expanded (time/date + quick toggles)
3. Music playback (album art, title, artist, progress, prev/play/pause/next)
4. Live activity notification (title/subtitle/indicator/action)
5. Battery charging + low battery alerts
6. Timer / countdown (pause/resume/cancel)
7. Incoming call (accept/decline)
8. Volume indicator (slider + %)
9. Brightness indicator (slider + %)
10. AirDrop transfer progress (file name, progress bar, sending/receiving)
11. Notification preview (app icon, title, message, dismiss)
12. Real-time status updates (ticking clock, live progress)
13. Context-aware expansion per active activity; high-priority auto-expands

## Interactions
- Click pill → expand/collapse; click away → collapse
- Auto-dismiss transient notifications; manual dismiss
- Music play/pause/skip actually toggles state + progress simulation
- Timer actually counts down
- Call accept/decline actually ends call
- Volume/brightness sliders actually update level
- AirDrop progress actually animates 0→100
- Demo control panel to trigger every state (functional, not mockup)

## Quality gates
- No visual glitches, overlapping elements, or abrupt transitions
- Responsive layout (small screens: narrower island)
- Keyboard/screen-reader friendly (ARIA, focus)
- 60–120 FPS spring animations
