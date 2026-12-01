# Build 49 — Standbild-Fokus

Standbild: Die 45-Sekunden-Startüberwachung endet, sobald die Vorschau bereit ist. Eine absichtlich pausierte Vorschau wird nicht als fehlgeschlagener Filmstart behandelt. Die eigene Zeitüberwachung beim Spulen bleibt aktiv.

Button-local navigation replaces the dialog-wide handler. Routing uses the originating control rather than mutable FocusState. Swift syntax, project graph and package checks passed. Xcode compilation and simulator/device focus tests are not available here. Verify backward → right → Play, forward → left → Play, repeat after seeking, and navigate down to Cancel/Accept and back.

# Build 48 — Rasterfokus

Gemeinsamer Kachelhandler: rechts am Zeilenende zum aktiven Tab, einschließlich unvollständiger letzter Zeile. Projekt- und Paketprüfungen bestanden. Kein Xcode-/Gerätetest hier möglich. Auf Apple TV alle drei Tabs mit 1, 2, 3 und 4 Suchtreffern prüfen.

# Build 47 — Hauptseitenstatus

Abgleichbutton entfernt, Status als Farbe plus Klartext, Einrichtungshinweis aktualisiert. Scan/Cleanup bleibt in Einstellungen verfügbar. Projekt- und Paketprüfungen bestanden. Keine Xcode-Kompilierung oder tvOS-Geräteprüfung in dieser Umgebung möglich.

# Build 46 validation — 2026-11-14

Changed: three-column gallery, compact modal card, focus return, single active playback session and nonisolated FFmpeg callback bridges to MainActor. Preview bounds are 300 seconds.

Portable Swift parsing, project graph, assets/vendor verifier and framework-identifier unit tests run before packaging. These are not Swift SDK typechecking or a device build. Xcode and Apple SDKs are unavailable.

Required device checks: open/close details from each column; folder navigation with no children and nested children; Back returns focus and scroll location; long descriptions scroll; edit/save/cancel returns to tile; play/resume both engines repeatedly, including rapid activation, immediate close, network timeout and unsupported input. Check callbacks after close and transitions during automatic fallback. Retest preview 120–300 s and media shorter than five minutes. Collect .ips crash report if termination recurs. Top Shelf is static artwork, not a new full-screen extension.