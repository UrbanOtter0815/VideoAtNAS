Build 53 – 2026-11-22

Passed: package verifier; native project graph; all application/test Swift syntax trees; shell syntax; eight framework identifier tests.
Added Swift tests: selected-folder scope, descendant exclusion, sibling exclusion. Swift runtime tests were not run: Xcode/Swift SDK unavailable.

Device checks required: add/remove a film in selected folder; confirm immediate catalog update and eventual NAS metadata create/delete; confirm no change to sibling/descendant metadata; revisit before/after ten seconds; network failure; cancellation by settings/full scan; growing file; manual metadata preservation.
NAS cleanup is not atomic; failures can leave partial cleanup for a later retry. No compiled or signed device archive produced in this environment.
