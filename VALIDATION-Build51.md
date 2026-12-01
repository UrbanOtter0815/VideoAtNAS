# Build 53 — 22.11.2026

## Änderung
Nur beim Öffnen der Ordneransicht bzw. eines Unterordners: direkte SMB-Auflistung, Veröffentlichung neuer Videos vor Online-/Bildabrufen, dann einzelne asynchrone Metadatenwarteschlange. Erfolgreiche Ordnerauflistungen haben zehn Sekunden Sperrfrist. Neue Unterordner werden ohne rekursive Suche sichtbar. Neue Pfade werden vor älteren wartenden Pfaden aus dem geöffneten Ordner eingereiht. Dateiattribute dienen nicht als Erkennungsdatum; lokale Größenangaben werden für beendete Kopiervorgänge aktualisiert. Keine neuen persistenten Felder, keine Umbenennungserkennung, keine Änderung bestehender NAS-Metadaten durch den selektiven Scan. Automatische Zuordnung nur für bislang fehlende Metadatensätze; vorhandene NAS-Daten haben Vorrang.

## Ausgeführte Prüfungen
- Alle App-Swiftdateien mit tree-sitter geparst (kein SDK-Typecheck).
- Projektgraph und Paketprüfung bestanden.
- Acht vorhandene Framework-ID-Tests bestanden.
- Shellsyntax der Release-/Simulator-Skripte geprüft.
- Models.swift, Storage.swift und NASClient.swift bytegleich mit dem gelieferten Build50. Vollständiger Scan-/Cleanup-Verarbeitungskern unverändert; davor werden selektive Hintergrundarbeiten beendet.
- ZIP-Integrität geprüft.

## Nicht hier ausführbar
Kein macOS/Xcode/tvOS-SDK: keine signierte App erzeugt, keine Swift-SDK-Kompilierung, kein NAS-/Gerätetest. Das Paket enthält das vollständige Xcode-Projekt und Release-Skript.

## Abnahme auf Apple TV
1. Ordner mit bestehenden Metadaten öffnen: keine Änderung vorhandener Angaben oder Wiedergabepositionen.
2. Neues Video mit altem Dateidatum hineinkopieren, nach Kopierende Ordner öffnen: sofortige Kachel vor TMDB; später Metadaten/Bild. Automatik aus: nur bestehende NAS-Metadaten lesen.
3. Unterordner ohne katalogisierte Videos neu anlegen: er ist nach dem Öffnen des Elternordners navigierbar.
4. Schnell hin-/herwechseln: innerhalb zehn Sekunden kein erneuter erfolgreicher Listing-Auftrag für denselben Ordner; Fokus und Scrollposition werden durch nachgeladene Metadaten nicht explizit verändert.
5. Während TMDB läuft navigieren/abspielen/bearbeiten. Bestehende manuelle Daten auf NAS vor automatischem Speichern erneut lesen; parallele Änderungen anderer Geräte sind weiterhin keine atomare Transaktion.
6. NAS trennen oder Listing abbrechen: bisherige Einträge bleiben sichtbar; keine Metadatenlöschung. Nach Fehler ist erneutes Öffnen ohne erfolgreiche Sperrfrist möglich.
7. Einstellungen-Abgleich und Cleanup wie bisher vollständig ausführen; keine selektive Ordneraktualisierung währenddessen.
8. Datei noch während des Kopierens entdecken: automatische Verarbeitung kann zurückgestellt werden; nach Kopierende und Sperrfrist erneut öffnen.
