# Video@NAS — Version 1.0 · Build 53

## Automatischer Ordnerabgleich mit Metadatenbereinigung

Beim Öffnen eines Ordners nach zehn Sekunden Sperrfrist wird nur dessen direkte SMB-Liste vollständig gelesen. Neue Videos erscheinen sofort und erhalten priorisiert fehlende NAS-/TMDB-Metadaten im Hintergrund. Gelöschte Videos werden aus dem lokalen Katalog entfernt. Anschließend bereinigt dieselbe Hintergrundwarteschlange verwaiste NAS-Metadaten, Bilder und Revisionen ausschließlich dieses Ordners mit der bestehenden Cleanup-Routine. Unterordner bleiben unberührt. Kein manuelles Ordnerscan-Menü.

Bei fehlgeschlagenem oder unvollständigem Verzeichnislesen werden keine Filme entfernt und kein Cleanup eingeplant. Cleanup kontrolliert unmittelbar vor dem Löschen erneut die Abwesenheit des Videos; unbekannte Dateien und fremde Datensätze bleiben geschützt. Netzwerkfehler während des Cleanup können eine teilweise Bereinigung hinterlassen, die beim nächsten Ordneraufruf erneut versucht wird. Keine atomare NAS-Transaktion. Bestehende manuelle Angaben und das Metadatenformat bleiben unverändert.

Settings-Abgleich und Cleanup verwenden beide die vollständige rekursive Bereinigung. Die Ordner-Warteschlange wird während Settings-Abgleich, Konfiguration oder Editoraktionen pausiert. Nach erfolgreichem Gesamtabgleich werden alte Ordner-Snapshots verworfen.

Xcode-Kompilierung und Apple-TV-/NAS-Test stehen aus.

# Video@NAS — Version 1.0 · Build 53

## Ordnerscan und Settings-Abgleich getrennt

Beim Öffnen eines Ordners wird nur dessen direkte Dateiliste gelesen. Fehlende Filme werden nach erfolgreichem Lesen ausschließlich aus der aktuellen Ordneranzeige ausgeblendet. Ihr lokaler Katalogdatensatz sowie alle NAS-Metadaten bleiben erhalten. Bei Fehlern bleibt die bisherige Anzeige bestehen. Neu gefundene Videos werden sofort aufgenommen; neue und fehlende Metadaten werden anschließend priorisiert ergänzt. Keine neuen persistenten Metadatenfelder.

Settings: „Bibliothek abgleichen“ aktualisiert den vollständigen Katalog rekursiv und entfernt nicht mehr vorhandene Filme aus dem lokalen Katalog, ohne NAS-Metadaten zu löschen. „Cleanup Metadaten“ führt den vollständigen Abgleich aus und löscht anschließend sicher geprüfte verwaiste NAS-Datensätze samt Bildern. Ordnerwechsel lösen keinen vollständigen Abgleich und kein Cleanup aus.

Die Ordneranzeige merkt erfolgreiche Listen nur während der aktuellen App-Sitzung (10 Sekunden Mindestabstand). Alle Filme kann entfernte Einträge bis zum vollständigen Abgleich weiter anzeigen. Bei Umbenennungen werden bestehende Daten nicht automatisch übertragen. macOS/Xcode- und Gerätetest stehen aus.

# Video@NAS — Version 1.0 · Build 53

## Neu in Build 53: selektiver Ordnerscan

Nur die Ansicht Ordner liest beim Öffnen eines Verzeichnisses dessen direkte SMB-Einträge ein. Neue Pfade erscheinen vor TMDB- und Bildabrufen; vorhandene Einträge, Metadaten und Wiedergabepositionen bleiben erhalten. Frisch entdeckte Unterordner sind sofort navigierbar. Keine rekursive Suche beim Ordnerwechsel. Erfolgreich geprüfte Ordner werden frühestens nach zehn Sekunden erneut geprüft.

Eine einzelne asynchrone Warteschlange ergänzt fehlende NAS-Metadaten und bei aktivierter Automatik TMDB-Daten für neue Dateien. Der zuletzt geöffnete Ordner erhält Vorrang vor wartenden Einträgen; laufende Anfragen dürfen fertig werden. Kein dauerhaftes first-seen-Feld und keine Schemaänderung. Neue Videoinhalte werden beim schnellen Scan nicht gelesen. Bei noch wachsender Dateigröße wird die automatische Zuordnung zurückgestellt (erneutes Öffnen nach Abschluss des Kopierens). Fehler erhalten den Katalog und werden im Status/Abgleichbericht gemeldet.

Der vollständige Abgleich und Cleanup aus den Einstellungen behält seinen bisherigen Ablauf. Vor vollständigem Scan, Konfigurationswechsel und Metadatenbearbeitung werden laufende automatische Ergänzungen abgebrochen und abgewartet. Keine OS-Hintergrundausführung bei geschlossener App.

Prüfgrenze: Xcode und Apple-TV-SDK fehlen hier; Kompilierung und SMB-/Fokus-/Wiedergabetest auf dem Gerät erforderlich.

## Build 50: Statuszeile unten entfernt

Der Statusmeldungstext unter der Galerie entfällt. Ampel mit Text oben, Fortschrittsanzeigen und Abgleichbericht bleiben erhalten.

Standbild: Die 45-Sekunden-Startüberwachung endet, sobald die Vorschau bereit ist. Eine absichtlich pausierte Vorschau wird nicht als fehlgeschlagener Filmstart behandelt. Die eigene Zeitüberwachung beim Spulen bleibt aktiv.

Apple-TV-App von Stephan Stumpf in 2026. Deutschsprachige SwiftUI-Oberfläche mit Thumbnail-Galerie und Filmdetails, rekursivem SMB-Zugriff und bearbeitbaren Filmangaben. Die Gestaltung orientiert sich an den freigegebenen Entwürfen; die Bedienung nutzt die nativen tvOS-Fokus- und Texteingabefunktionen.

## Neu in Build 49: Standbild-Fokus nach Zeitsprüngen

Richtungsbefehle werden an den einzelnen Buttons behandelt, ausgehend vom auslösenden Button statt vom eventuell bereits durch tvOS veränderten Fokuszustand. Damit wird ein Links-/Rechts-Befehl nicht nochmals auf die nachfolgende Taste angewendet. Von beiden Sprungtasten bleibt Play/Pause direkt erreichbar, ohne Umweg über die Zeitlinie. Die bisherigen expliziten Wege zu Abbrechen/Bildübernahme bleiben erhalten.

Abgleichen bleibt von der Hauptseite entfernt; NAS-Status mit Ampelpunkt und Text aus Build 47 ist enthalten. Cleanup und Abgleich sind über die Einstellungen erreichbar. Projektprüfungen sind hier möglich, Simulator- und Apple-TV-Fokustest benötigen Xcode.

## Neu in Build 48: Rechts vom Raster ins Menü

In Alle Filme, Ordner und Weitersehen führt Pfeil rechts von der rechten Filmkachel einer Zeile zum aktiven Hauptmenüpunkt. Das gilt auch für die letzte Kachel einer unvollständigen Zeile und bei gefilterter Suche. Innerhalb einer vollständigen Zeile bleibt die normale Rechtsnavigation erhalten.

## Neu in Build 47: Hauptseite ohne Abgleichbutton

Der Button Abgleichen/Abbrechen entfällt auf der Hauptseite. Einstellungen → Bibliothek pflegen → Cleanup Metadaten führt weiterhin den vollständigen Scan aus. Der Abgleichbericht bleibt lesbar. Die Statusanzeige nutzt Farbe und Text: Grün bei bestätigter NAS-Verbindung, Gelb/Orange bei Verarbeitung, fehlender Einrichtung oder ungeprüfter Verbindung, Rot bei gemeldetem Fehler. Die Verbindung wird dadurch nicht zusätzlich im Hintergrund geprüft. Der ausführliche Statustext bleibt unten sichtbar.

## Neu in Build 46: Dreispaltige Galerie und schwebende Filminformationen

Alle Filme und Weitersehen nutzen den Platz für drei Thumbnail-Spalten. Ordner zeigt links die bisherige Ordnernavigation und rechts ebenfalls drei Spalten. Erst OK auf einer Filmkachel öffnet das kompakte schwebende Fenster nach Variante A: Bild links, Informationen und Abspielen/Fortsetzen sowie Details bearbeiten rechts. Zurück schließt das Fenster; der Fokus kehrt zur Filmkachel zurück. Der Hintergrund ist währenddessen gesperrt, der Scrollbereich behält seine Identität.

Wiedergabestart: ein bereits präsentierter Player blockiert weitere Starts. FFmpeg-Delegate-Rückmeldungen wechseln vor UI-Änderungen ausdrücklich zum MainActor; Fehlerbehandlung und Decoderabbau erfolgen außerhalb des nativen Delegate-Aufrufstapels. Alte Player-Rückmeldungen werden anhand der Playeridentität ignoriert. Apple und FFmpeg bleiben auswählbar. Ohne Absturzbericht ist die Ursache der seltenen Beendigung nicht bestätigt; diese Absicherungen sind kein Nachweis einer vollständigen Fehlerbehebung.

Die Standbildauswahl umfasst fünf Minuten (300 Sekunden), bei kürzeren Videos deren gesamte Laufzeit. Das freigegebene Filmarchiv-Branding mit „Deine Filme. Dein NAS. Dein Kino.“ ist enthalten.

Prüfstatus: Syntax- und Strukturprüfungen; kein macOS/Xcode, daher keine SDK-Kompilierung, Signierung oder Apple-TV-Abnahme in dieser Umgebung. Release-Archiv lokal über `bash Scripts/build-release.sh` erstellen.

## Neu in Build 45: Fokus in der Standbildauswahl

Pfeil unten führt von Zurück und Play/Pause zu Abbrechen, von Vorwärts zur Bildübernahme. Ist die Bildübernahme gesperrt, führt der Weg zu Abbrechen. Pfeil oben führt von den Aktionen zurück zur entsprechenden Sprungtaste und von der Wiedergabesteuerung zur Zeitlinie. Links/Rechts wechselt ausdrücklich zwischen den Aktionen beziehungsweise Wiedergabetasten. Wird die fokussierte Bildübernahme gesperrt, erhält Abbrechen den Fokus. Steuerung und Positionierung bleiben unverändert.

Release-Archiv: `Build/VideoAtNAS-Build45.xcarchive`. Vollständiges Projekt entpacken, öffnen und mit Xcode bauen. Die Fokuswege sind im Code geprüft; Simulator- und Apple-TV-Abnahme stehen aus.

## Version 1.0 · Release · Build 44

Release-Stand vom 13. November 2026 auf Basis von Build 43. Versionsnummer 1.0 und fortlaufende Buildnummer 44 sind in Debug/Release, Info.plist-Auflösung, Über-Ansicht, Hilfe und Build-Skripten konsistent gesetzt. Keine zusätzlichen Funktionsänderungen gegenüber Build 43.

Enthalten: rekursive NAS-Bibliothek, Ordnernavigation, TMDB-Suche mit sechs bewerteten Treffern und Serienerkennung, bearbeitbare NAS-Metadaten und Bilder, Cleanup Metadaten, Apple-/FFmpeg-Wiedergabe, manuelle Standbildauswahl und reduzierte Symbolsteuerung mit automatischer Ausblendung.

Zum Erstellen des signierten Release-Archivs auf dem Mac:

```bash
bash Scripts/build-release.sh
```

Das Skript prüft Abhängigkeiten, führt Swift-Tests aus und archiviert die Release-Konfiguration für tvOS mit Team VB36H697U7. Ergebnis: `Build/VideoAtNAS-Build44.xcarchive`; Protokoll: `Build/Build44-release.log`. Paketversionen bleiben gepinnt; Metal-Toolchain und vollständiger FFmpegKit-Download sind erforderlich. Das ZIP enthält das Xcode-Quellprojekt, kein bereits kompiliertes oder signiertes Archiv. Version 1.0 ist die gewünschte Release-Bezeichnung; sie ersetzt keine Geräteabnahme. Öffentliche Verteilung wurde nicht vorgenommen.

## Neu in Build 43: automatische Ausblendung unabhängig vom Fokus

Die Wiedergabesteuerung wird bei bereitem Player nach acht Sekunden ohne Eingabe ausgeblendet, auch bei Pause und unabhängig vom fokussierten Button. Aktive Zeitwahl und geöffnete Wiedergabeoptionen verhindern das Ausblenden. Das Mehr-Menü öffnet einen eigenen Optionsdialog, dessen Präsentationszustand explizit verfolgt wird. Nach Schließen beginnt die Acht-Sekunden-Frist neu und der Fokus kehrt zum Mehr-Button zurück. Richtungstaste/OK blendet die Steuerung wieder ein. Standbildbedienung bleibt sichtbar. Fehlerdialoge werden nicht automatisch versteckt.

## Neu in Build 42: reduzierte Steuerung und schnellere Standbildnavigation

Film und Standbild verwenden dieselben drei Symbolbuttons: zurück, Play/Pause, vorwärts. Ein Druck springt 10 Sekunden, ein zweiter innerhalb von 0,5 Sekunden erweitert das gemeinsame Ziel auf insgesamt 60 Sekunden; weitere schnelle Eingaben ergänzen je 60 Sekunden. Erst nach Ende der Eingabefolge wird ein Sprung ausgeführt. Gedrückthalten ist nicht als eigene Geste implementiert. Die direkt fokussierbare Zeitlinie wählt Ziele in 30-Sekunden-Schritten; OK bestätigt, Auf/Ab verwirft. Die Filmansicht bündelt Tonspuren, Untertitel und Bibliothek im Mehr-Menü.

Die Standbildvorschau startet pausiert. Pause reagiert auch während eines laufenden Bildabrufs. FFmpeg verwendet schnelle statt framegenaue Sprünge und akzeptiert das erste frische dekodierte Bild; die tatsächlich erreichte Bildzeit wird angezeigt und gespeichert. Dadurch können Ziel- und Bildzeit voneinander abweichen. Apple erzeugt das Bild direkt, ohne zuvor zusätzlich den Player zu spulen, mit 0,5 Sekunden Toleranz. Beim Abspielen wird der Decoder bei Bedarf einmal zur sichtbaren Bildposition bewegt. Sitzungsisolierung und Bildprüfung bleiben erhalten.

Projektprüfungen sind hier möglich; Geschwindigkeit, Pausenverhalten und Fokus müssen mit Apple/FFmpeg auf dem NAS und Apple TV getestet werden. Kein auf macOS kompiliertes Gerätearchiv.

## Neu in Build 41: Cleanup Metadaten

Unter Einstellungen → Bibliothek pflegen startet **Cleanup Metadaten** einen vollständigen rekursiven Abgleich mit der gespeicherten NAS-Konfiguration. Neue Videos werden aufgenommen; die vorhandene TMDB-Automatik gilt weiterhin. NAS-Einstellungsänderungen zuvor speichern. Während der Arbeit werden Fortschritt, Ergebnis und Abbruch angeboten.

Erst nach vollständigem, striktem Scan und erfolgreichem Speichern des lokalen Katalogs werden NAS-Metadaten geprüft. Ein Kandidat muss zur aktuellen Bibliothek und zum gescannten Videobereich gehören, einen passenden Pfad-Hash besitzen und ausschließlich bekannte Revisionen/Bilder enthalten. Alle Revisionen werden vor der ersten Löschung geprüft. Fehler bei Verzeichniszugriff oder JSON-Prüfung führen zum Abbruch. Unbekannte Dateien, laufende Schreibdateien, verborgene/out-of-scope Videos und fremde Bibliotheken werden beibehalten. Lebende Metadatenreferenzen auf Bilder schützen diese vor Cleanup.

Für verwaiste Einträge wird die Abwesenheit des Videos durch erfolgreiche Verzeichnisauflistungen geprüft und unmittelbar vor der Löschung erneut kontrolliert. Geänderte Metadatenverzeichnisse werden übersprungen. Revisionen und zugehörige Bilder werden gelöscht; anschließend nur das leere Verzeichnis, niemals rekursiv. Videodateien werden nicht gelöscht. Cleanup überträgt keine Angaben nach einer Umbenennung. Der normale Abgleich löscht weiterhin keine NAS-Metadaten.

Bei einem Fehler/Abbruch während der Löschphase können bereits einzelne Dateien entfernt sein; das Ergebnis nennt den letzten Fortschritt und den Abbruch. Es gibt keine atomare NAS-Transaktion und keine bibliotheksübergreifende Schreibsperre; Cleanup möglichst ohne parallele Bearbeitung auf anderen Geräten durchführen. Der bereits vollständig aktualisierte Katalog bleibt erhalten.

## Neu in Build 40: Ordnergalerie ohne alten Scrollzustand

Beim Wechsel des Ordners oder der Hauptansicht erhält die Film-Scrollansicht eine neue Identität. Dadurch werden Scrollposition und Lazy-Raster des vorherigen Ordners nicht übernommen. Auswahl und Bilderaktualisierungen innerhalb desselben Ordners setzen die Scrollposition nicht zurück. Die Galerie erhält eine explizit verfügbare Breite/Höhe. Die erste Filmauswahl wird direkt aus dem Zielordner ermittelt; Fokusmeldungen für Filme außerhalb der aktuellen Trefferliste werden ignoriert. Nach oben bleibt die Rückkehr zum zuvor geöffneten Unterordner erhalten.

Prüfung auf Apple TV noch erforderlich: einen langen Ordner weit nach unten scrollen, anschließend einen kurzen Ordner wie Monty Python öffnen; wiederholt vor/zurück wechseln und zwischen Alle Filme/Ordner wechseln. Das Projekt ist hier strukturell geprüft, kein auf macOS kompiliertes Gerätearchiv.

## Neu in Build 39: Serien anhand von Staffel und Episode abgleichen

Dateianfänge S01E01, S01-E01 und S01 - E01 werden vor der Nummernbereinigung erkannt. Reine Staffelordner (S01, Staffel 1, Season 1) werden übersprungen, der nächste informative Elternordner liefert den Seriennamen. Eine widersprechende Staffelnummer im Ordner senkt die Bewertung und sperrt die automatische Zuordnung. Dateipfade bleiben unverändert.

Beispiel: `/Games of Thrones/Staffel 1/s01e01 - der Winter naht.mkv` sucht über TMDB `search/tv` nach **Games of Thrones**. Die Episode S01E01 wird für die Kandidaten über `tv/{id}/season/1/episode/1` geprüft. Titelähnlichkeit der Serie zählt 65 %, der deutsche Episodentitel 35 %. Automatische Übernahme verlangt mindestens 90 % Serienähnlichkeit (oder exakten Titel), mindestens 90 % Episodentitelähnlichkeit, existierende Episode, keine Nummern-/Ordnerkonflikte und mindestens acht Punkte Vorsprung. Ohne Episodentitel bleibt die Bestätigung manuell. Ein passender Treffer wird als **Game of Thrones – S01E01 – Der Winter naht** gespeichert.

Manuelle Seriensuche zeigt weiterhin bis zu sechs bewertete Karten in zwei Spalten und drei Zeilen; jede Karte nennt Staffel/Folge und den gefundenen Episodentitel. Die erste Ergebnisseite wird nach Serienähnlichkeit vorgeordnet; bis zu sechs Kandidaten werden auf die konkrete Episode geprüft. Automatik prüft höchstens 20 Serienkandidaten; bei mehr Kandidaten ist manuelle Eingrenzung erforderlich. Authentifizierungs-, Netzwerk- und Datenfehler werden nicht als fehlende Episode behandelt. Episodenjahr stammt aus dem Ausstrahlungsdatum und wird nicht mit dem Startjahr der Serie verwechselt.

NAS-Datensätze speichern zusätzlich optional `tmdbEpisode` (Staffel/Episode); `tmdbID` enthält dann die Serien-ID. Alte Film-Datensätze bleiben lesbar. Bildreparatur verwendet bei Serien den Episoden-Endpunkt. Bestehende Zuordnungen und manuelle Angaben werden beim automatischen Scan weiterhin erhalten. Standbild-Sitzungsabsicherung aus Build 38 bleibt enthalten. Xcode-Kompilierung und Apple-TV-Gerätetest sind hier nicht möglich.

## Neu in Build 37: richtige Videofläche pro Standbildsitzung

Die FFmpeg-Videofläche tauscht bei einer aktualisierten SwiftUI-Ansicht jetzt die native Playeransicht aus, statt die zuvor eingesetzte Ansicht weiter anzuzeigen. Filmeditoren werden nach Videopfad getrennt; jede Öffnung der Standbildauswahl erhält eine neue Sitzungsidentität. Apple-Vorschau-URLs sind pro Asset eindeutig. Eine Sitzung darf nur ein Video vorbereiten und nur für dieses ein Standbild zurückgeben. Bildcache und Ladeaufträge bleiben auf die Sitzung begrenzt.

Gerätetest noch erforderlich: Video A öffnen, Standbild abbrechen/übernehmen, dann Video B öffnen; wiederholen mit Apple, FFmpeg und Automatisch sowie identischen Dateinamen in verschiedenen Ordnern. macOS/Xcode sind hier nicht verfügbar.

## Neu in Build 36: Standbildsprünge bleiben pausiert

Jeder Positionswechsel im Standbildmodus setzt die Wiedergabeabsicht direkt im gemeinsamen Player auf Pause, auch bei abgewiesenen oder überlappenden Anfragen. Nach Abschluss wird erneut Pause gesetzt. Nur ausdrückliches Play setzt die Vorschau fort. Das gilt für Apple und FFmpeg. Die vorhandene Pause beim Druck auf die ±5-Sekunden-Tasten bleibt zusätzlich bestehen.

## Neu in Build 35: Standbildauswahl ohne 1-Sekunden-Sprünge

Die Tasten −1 s und +1 s sind vollständig aus der Standbildauswahl entfernt. Es bleiben −5 s, Play / Pause und +5 s. Die 120-Sekunden-Grenze und die Optimierungen aus Build 34 bleiben erhalten.

## Neu in Build 34: bedienbare Standbildauswahl

Sprungtasten bleiben beim Laden fokussierbar. Schnelle Eingaben werden 350 ms gesammelt und von genau einem Worker zum jeweils letzten Ziel verarbeitet. Währenddessen bleibt das vorherige Bild sichtbar; eine kurze Statuszeile ersetzt den wiederkehrenden Ladeindikator. Übernehmen bleibt bis zum passenden neuen Bild gesperrt. Zwölf zuletzt geladene Standbilder werden sitzungsweise im Speicher gehalten. Play/Pause wartet weiterhin auf den laufenden Vorgang, Abbrechen ist jederzeit möglich.

FFmpeg löscht das alte Ausgabebild vor statt nach dem Seek. Damit wird ein bereits neu dekodiertes Bild nicht nachträglich verworfen. Apple-Standbilder werden mit maximal 1280 × 720 Pixeln erzeugt. NAS-/Decoderwartezeiten können weiterhin auftreten; die Änderung garantiert keine bestimmte Ladezeit. Gerätetest mit den betroffenen Dateien steht aus.

Die sechs bewerteten TMDB-Treffer in zwei Spalten mit drei Zeilen bleiben enthalten.

## Neu in Build 33: TMDB-Treffer bewerten

Manuelle Suche und automatischer Abgleich bewerten jetzt Titelähnlichkeit statt ausschließlich Titelgleichheit. Verglichen werden deutscher und Originaltitel, einschließlich Unicode-/Umlautaufbereitung und der vorhandenen Suchvorschläge aus Datei und Elternordner. Wortüberschneidung und Schreibabstand liefern eine Titelwertung. Ein passendes Jahr erhöht die Wertung; ein abweichendes Jahr senkt sie. Ziffern und römische Fortsetzungsnummern II–X werden gesondert geprüft. Die Suchanfrage bleibt ohne Jahresfilter.

Die manuelle Auswahl zeigt die sechs höchstbewerteten Ergebnisse der ersten TMDB-Ergebnisseite in zwei Spalten mit drei Zeilen. Jede Karte nennt lokale Relevanzpunkte von 0 bis 100 und die Gründe. Diese Punkte sind weder eine Wahrscheinlichkeit noch die TMDB-Zuschauerbewertung. Gleichstände behalten die TMDB-Reihenfolge; Treffer bleiben manuell wählbar, auch bei abweichendem Jahr.

Automatisch werden exakte Titel nur bei eindeutiger Zuordnung übernommen. Eine unscharfe Zuordnung erfordert zusätzlich ein übereinstimmendes Jahr, mindestens 94 Prozent interne Titelähnlichkeit, einen Titel ab zwölf Zeichen und einen Vorsprung von mindestens acht Relevanzpunkten. Abweichende Jahres- oder Fortsetzungsnummern werden nie automatisch übernommen. Ohne Jahr bleiben unscharfe Treffer zur Bestätigung offen. Bestehende NAS-Zuordnungen und manuelle Änderungen werden nicht neu bewertet oder überschrieben.

Die bereits vorhandene Standbildintegration mit Apple/FFmpeg, 120-Sekunden-Grenze und sechs TMDB-Karten bleibt enthalten. Automatik verwendet dieselbe Enginewahl wie die Wiedergabe; FFmpeg-Standbildvorschau bleibt ohne Ton. Diese Version ergänzt Film-Trefferbewertung; ein eigener TMDB-Serien-/Episoden-Endpunkt ist nicht enthalten.

## Neu in Build 32: Einheitlicher Unicode-Suchtext für TMDB

Alle TMDB-Suchanfragen werden unmittelbar vor der URL-Erzeugung auf Unicode NFC normalisiert. Zerlegte Umlaute wie U plus kombinierendes Trema werden so genauso übertragen wie ein neu eingegebenes Ü. Unsichtbare Formatzeichen (u. a. BOM, Zero Width Space und Soft Hyphen) werden entfernt, besondere Leerzeichen/Steuerzeichen zu normalen Leerzeichen und mehrfache Leerzeichen zu einem Abstand vereinheitlicht. Die manuelle Suche und automatische Erkennung verwenden dieselbe Aufbereitung. Auch der Titelvergleich normalisiert Unicode vor der Umlautersetzung.

Zuerst wird der bereinigte Originaltitel gesucht. Nur bei einer leeren Antwort wird zusätzlich mit ä/ö/ü/ß als ae/oe/ue/ss gesucht. Erfolgreiche Originaltreffer behalten ihre Reihenfolge; Netzwerk-/Zugangsfehler werden nicht als „keine Treffer“ behandelt. Originaldateinamen und gespeicherte Titel bleiben unverändert. Eine manuelle ASCII-Eingabe wird nicht umgekehrt in vermeintliche Umlaute umgeschrieben.

Ohne den konkreten problematischen Suchtext ist nicht bestätigt, welche Unicode-/Formatzeichen im gemeldeten Fall enthalten waren. Die Korrektur adressiert diese Unterschiede; Offline-Regressionstests für zerlegtes Ü, unsichtbare Zeichen, Leerzeichen und ASCII-Fallback liegen bei und müssen auf dem Mac ausgeführt werden.

## Neu in Build 31: Stumme FFmpeg-Standbildvorschau und begrenzter NAS-Lesecache

Die FFmpeg-Standbildvorschau initialisiert keine Tonspur mehr. Damit entfallen Audio-Dekodierung, deren begrenzte Warteschlangen und Audio-Pufferbedingungen während der Bildsuche. Play/Pause in dieser Vorschau ist bewusst ohne Ton; normale Filmwiedergabe und ihre Tonspuren bleiben unverändert. Apple-Vorschauen werden nicht umgestellt.

Nur FFmpeg-Standbildsitzungen halten bereits gelesene NAS-Blöcke in einem nach Bytes begrenzten LRU-Cache (8 MiB, Blöcke bis 256 KiB). Wiederholte Zugriffe auf Containerindex oder nahe Videobereiche müssen dadurch nicht erneut vom NAS gelesen werden. Der Cache gehört zur Sitzung; er wird nicht auf Disk geschrieben. Normaler Filmzugriff bleibt bei seinem bisherigen einzelnen Lesepuffer. Es wird kein vollständiger Film heruntergeladen.

Nach einem erfolgreichen Standbildsprung protokolliert die Xcode-Konsole Player, Zielposition sowie getrennte Zeiten für Positionswechsel, Bilderzeugung und Gesamtvorgang unter „Standbild [...]“. Dies ermöglicht eine Messung auf dem Gerät, falls Wartezeiten verbleiben. Der Spinner kennzeichnet weiterhin echte Arbeit und wird nicht nur ausgeblendet. Exaktes Dekodieren und NAS-Latenz können weiterhin Zeit benötigen; kein gemessener Geschwindigkeitsgewinn wird ohne Gerätetest behauptet.

## Neu in Build 30: Fokus beim Zurückgehen im Ordnerbaum

Übergeordneter Ordner merkt sich den gerade verlassenen Unterordner. In der Elternansicht wird dieser Eintrag bei Bedarf sichtbar gescrollt und wieder fokussiert, statt immer den ersten Ordner zu wählen. Dies gilt pro Aufwärtsschritt auch für tief verschachtelte Verzeichnisse. Ist der Eintrag inzwischen verschwunden, wird wie bisher auf den ersten verfügbaren Ordner beziehungsweise Film zurückgefallen. Neue Abwärtsschritte setzen das Rücksprungziel zurück. Veraltete Fokusaufträge werden bei schneller Navigation verworfen.

## Neu in Build 29: Schnellere FFmpeg-Standbildsuche und eine Ladeanzeige

Die Suche nach dem neu dekodierten FFmpeg-Bild läuft nicht mehr mit höchstens zehn Bildern pro Sekunde, sondern prüft nach spätestens etwa 16 Millisekunden erneut. Die gesamte Wartegrenze bleibt mit einer monotonen Uhr bei 15 Sekunden; sie wird nicht durch die höhere Prüfrate verkürzt. Insbesondere bereits dekodierte Zwischenbilder können dadurch schneller durchlaufen werden.

Nur die FFmpeg-Standbildvorschau verwendet einen kleineren gewünschten Vorwärtspuffer von 0,25 Sekunden und einen maximalen zeitbasierten Puffer von zwei Sekunden. Die Filmwiedergabe behält drei beziehungsweise 15 Sekunden. Es wird weiterhin ein frisches Bild nahe dem Ziel geprüft und dessen tatsächliche relative Zeit gespeichert. Exaktes Dekodieren, Keyframe-Abstände und NAS-Zugriffszeiten können weiterhin Wartezeiten verursachen; eine gemessene Beschleunigung auf dem Gerät kann hier nicht zugesichert werden.

Statt zweier gleichzeitiger Spinner gibt es eine Ladeanzeige unterhalb des Bildes. Das zuletzt sichtbare Bild bleibt während des Ladens sichtbar, wird aber nicht als neu gewähltes Bild übernommen. Die Bedienelemente bleiben bis zum Abschluss gegen überlappende Sprünge gesperrt.

## Neu in Build 28: FFmpeg-Standbild nach Positionswechsel

Die Standbildprüfung rechnet FFmpeg-Präsentationszeiten jetzt auf dieselbe relative Filmzeit um wie die Zeitanzeige. Container mit einem von null abweichenden Zeitstart (insbesondere MPEG/TS) dürfen dadurch trotz gültigem Bild nicht mehr allein wegen des PTS-Versatzes abgelehnt werden. Auch der genaue Seek-Filter der mitgelieferten KSPlayer-Version vergleicht nun absolute Bildzeiten mit einem absoluten Ziel (Filmziel plus Containerstart). Die normale Filmwiedergabe bleibt bei Schlüsselbildsprüngen.

Nach erfolgreichem Decoder-Sprung wird der alte Bildpuffer geleert und dessen Zeitstempel ungültig gesetzt. Die Übernahme wartet weiterhin auf ein neues dekodiertes Bild nahe dem Ziel; ein altes Bild wird nicht als Erfolg angenommen. Der tatsächliche Bildzeitpunkt wird relativ zum Filmanfang gespeichert. Die Grenze von 120 Sekunden, Serien-/Filmzuordnung und NAS-Editorbasis aus Build 27 bleiben erhalten.

Das Screenshot-Symptom ist erkannt, die Zeitachsenkorrektur ist im Code geprüft. Die konkrete Datei und NAS-Verbindung sind hier nicht verfügbar; ein erfolgreicher Test mit dem gemeldeten Video kann deshalb nicht zugesichert werden. macOS/Xcode sind hier nicht vorhanden.

## Neu in Build 27: Aktueller NAS-Stand und vollständiger Dateiname

Unter „Aus:“ wird bei einem dateibasierten Suchvorschlag jetzt der Originaldateiname einschließlich Erweiterung angezeigt, beispielsweise `Alpha (ger) 2018.mkv`. Stammt der Suchvorschlag aus einem Ordner, bleibt dessen tatsächlicher Name erhalten.

Vor der ersten Eingabe lädt Details bearbeiten den aktuellen Metadatensatz direkt vom NAS. Dieser Stand bildet die feste Vergleichsbasis der Bearbeitung. Ein alter lokaler Galeriekatalog wird dafür nicht mehr verwendet. Titel, TMDB-Zuordnung und Bildquelle werden aus diesem Stand initialisiert. Ein abgebrochener früherer Abgleich oder Änderungen auf einem anderen Gerät vor dem Öffnen erfordern dadurch keinen vollständigen Neuabgleich.

Bis zum erfolgreichen Lesen sind Eingabefelder, Bildauswahl und Speichern gesperrt. Bei einem Lesefehler kann NAS-Daten erneut laden verwendet oder der Editor geschlossen werden. Es wird kein vermeintlich leerer Datensatz zum Überschreiben verwendet. Nach Rückkehr aus TMDB-Suche, Standbild oder Bildauswahl wird die Vergleichsbasis nicht erneut geladen; der Entwurf bleibt erhalten. Speichern prüft weiterhin, ob seit dem Öffnen eine andere NAS-Revision entstanden ist, und blockiert dann ohne Überschreiben.

Die Änderung adressiert den veralteten Editor-Ausgangsstand; ohne Zugriff auf das betroffene NAS lässt sich nicht bestätigen, dass dies die einzige Ursache der gemeldeten Meldung war. Die Datumskorrektur allein aus Build 26 reichte dafür nicht aus. Standbild mit Playerwahl und sechs TMDB-Treffer bleiben enthalten.

## Neu in Build 26: Standbild mit Player-Auswahl, sechs TMDB-Treffer und Revisionsprüfung

Die Standbildvorschau übernimmt beim Öffnen die gespeicherte Player-Auswahl. Apple bleibt fest bei AVFoundation, FFmpeg verwendet KSMEPlayer auch für MP4. Automatisch nutzt dieselbe Containerwahl und denselben einmaligen Rückfall bei Apple-Startfehlern wie die Filmwiedergabe. Während laufender Vorschau wird nicht gewechselt. Der aktive Player steht im Vorschaubild. Die ersten 120 Sekunden bleiben auswählbar; Fortsetzenpositionen der Filme werden weder verwendet noch verändert.

Beim Springen wird pausiert und ein neu dekodiertes Bild angezeigt. Für FFmpeg werden genaue Sprünge angefordert und Bildzähler sowie tatsächliche Präsentationszeit geprüft: ein altes Bild darf nach dem Sprung nicht übernommen werden. Gibt es innerhalb von 15 Sekunden kein passendes neues Bild, erscheint ein Fehler. Das sichtbare Standbild samt Zeitstempel wird übernommen; erst Speichern im Editor schreibt es auf das NAS. Framegenauigkeit, HDR-Farbwiedergabe und unterstützte Formate müssen auf dem Gerät geprüft werden. Schließen bricht Anfragen ab und gibt Player und SMB-Zugriff frei.

Die manuelle TMDB-Suche zeigt bis zu sechs Treffer als zwei Spalten mit drei Zeilen. Auf/Ab bleibt in der jeweiligen Spalte; Links/Rechts wechselt innerhalb der Zeile. An den oberen/unteren Rändern geht es zu Suchfeld/Suchknopf beziehungsweise Zurück. Weniger als sechs Treffer bleiben möglich.

Neue NAS-Metadatensätze erhalten eine eindeutige Revisionskennung. Die Konfliktprüfung prüft weiterhin alle Inhalte, verwendet aber für neue Datensätze die Revision statt exakter Date-Gleichheit. Alte Datensätze bleiben lesbar und akzeptieren ausschließlich Zeitstempelabweichungen bis zu einer Mikrosekunde bei ansonsten identischen Inhalten. Speichern liefert den aus den geschriebenen JSON-Daten dekodierten Datensatz zurück. Neue, geänderte oder gelöschte fremde Revisionen bleiben Konflikte. Dies ist keine serverseitige atomare Sperre gegen gleichzeitig schreibende Geräte.

macOS/Xcode sind hier nicht verfügbar. Geliefert wird ein geprüftes Quellprojekt, kein kompiliertes oder signiertes Gerätearchiv. Der separat gemeldete AMSMB2-Importfehler ist ohne neues vollständiges Buildprotokoll weiterhin nicht diagnostiziert.

## Neu in Build 38: Standbildsitzung pro Öffnung

Die Standbildauswahl erhält beim Tastendruck ein eigenes Sitzungsobjekt mit unveränderlicher Videodatei und eigener Vorschau/Player-Instanz. Der Dialog wird über dieses Objekt präsentiert statt über einen Bool-Schalter mit separat verwalteter UUID. Übernehmen akzeptiert ausschließlich die weiterhin aktive Sitzung desselben Videopfads. Die Vorschau zeigt zur Kontrolle den vollständigen NAS-Pfad an. FFmpeg erhält eine eindeutige Medienidentität mit vollständigem Pfad; beim Schließen wird die alte native Videofläche ausgeblendet, entfernt und geleert, bevor der Decoder herunterfährt. Der Bildcache bleibt auf diese eine Öffnung beschränkt.

Die erneute Meldung aus Build 37 konnte hier ohne Apple TV nicht reproduziert werden. Diese Änderung beseitigt die wiederverwendbare Zustandshaltung im Dialog; eine bestätigte Behebung auf dem Gerät steht aus. Zum Prüfen A öffnen und schließen, B öffnen, anschließend A erneut öffnen; auch während des Ladens abbrechen und gleichnamige Dateien in verschiedenen Ordnern verwenden. Pfad, sichtbarer Inhalt und gespeichertes Bild müssen jeweils zusammenpassen.

## Neu in Build 25: gültige Framework-IDs und bestätigtes Icon

Das eingebettete FFmpeg-Framework `libshaderc_combined.framework` liefert eine ungültige Bundle-ID mit Unterstrichen. Eine letzte App-Buildphase prüft alle eingebetteten Framework-IDs. Nur bekannte `com.kintan.ksplayer.*`-IDs mit Unterstrichen werden in der eingebetteten Kopie auf Bindestriche korrigiert. Anschließend wird das geänderte Framework mit der aktuellen Build-Identität erneut signiert und die Signatur geprüft. Im Simulator ist Ad-hoc-Signierung möglich. Bei unbekannten ungültigen IDs, ID-Kollisionen oder Signierfehlern bricht der Build mit einer Fehlermeldung ab. Paket-Downloads, Frameworknamen und Swift-Imports werden nicht geändert. Die Phase läuft bei Debug und Release; das App-Target benötigt dafür deaktiviertes User Script Sandboxing. Die beiden SMB-Targets behalten ihre bisherigen Einstellungen.

Das am 13.11.2026 hochgeladene Icon ist jetzt die verbindliche Vorlage für App-Icon, Top Shelf und In-App-Logo. Die bisherigen Varianten sind damit ersetzt. Das Original liegt unter `Design/AppIcon-approved.jpg`.

Komplettes ZIP in einen neuen Ordner entpacken, Projekt öffnen, **Product → Clean Build Folder** und erneut bauen. Metal-Toolchain und FFmpeg-Paketdownload werden weiterhin benötigt. Der tatsächliche Xcode-/Apple-TV-Lauf kann in dieser Umgebung nicht geprüft werden.

## Neu in Build 24: Simulator-Architektur und NAS-Play-Icon

Im übermittelten Buildprotokoll wurde KSPlayer erfolgreich für arm64 gebaut; die App forderte zusätzlich x86_64 an. Das fehlende Modul war damit ein Architekturkonflikt, kein fehlender Download. Debug verwendet jetzt explizit `ONLY_ACTIVE_ARCH = YES`, Release weiterhin `NO`. Das Simulator-Skript gibt die Hostarchitektur für den gesamten Build einschließlich Swift-Paketen vor. Keine Architektur wird pauschal ausgeschlossen. Metal wurde im Protokoll bereits erfolgreich kompiliert.

Das App-Icon verwendet jetzt den bestätigten Entwurf „02 NAS Play“. Die zusätzlichen blauen Varianten sind Vorschläge und werden erst nach Auswahl übernommen.

Das komplette Projekt in einen neuen Ordner entpacken, öffnen und einmal **Product → Clean Build Folder** ausführen. Zum Ausführen einen konkreten Apple-TV-Simulator oder das physische Apple TV auswählen. macOS/Xcode sind hier nicht verfügbar; die Korrektur ist strukturell geprüft, noch nicht auf dem Gerät kompiliert.

## Neu in Build 23: Apple und FFmpeg mit gemeinsamer Bedienung

Unter **Einstellungen → Wiedergabe → Player** wählen:

| Auswahl | Verhalten |
| --- | --- |
| Automatisch (Standard) | MP4/M4V/MOV zuerst mit Apple; andere Container direkt mit FFmpeg. Bei einem Apple-Startfehler (auch nicht decodierbarer Tonspur) einmal auf FFmpeg ausweichen. |
| Apple | Immer AVPlayer verwenden. Bei Inkompatibilität Fehler anzeigen, kein stiller Wechsel. |
| FFmpeg | Immer KSMEPlayer aus KSPlayer verwenden, auch bei MP4. Kein Rückfall auf Apple. |

Die Auswahl wird sofort in UserDefaults auf diesem Apple TV gespeichert und bleibt nach einem Neustart erhalten. Sie ist unabhängig von NAS-Einstellungen und gilt ab dem nächsten geöffneten Film. Während tatsächlicher Wiedergabe findet kein automatischer Enginewechsel statt. Ein Fehler während eines laufenden Films wird angezeigt. Der aktive Player steht oben rechts und im Wiedergabebericht.

Beide Player haben dieselbe Oberfläche: Play/Pause, ±10/±60 Sekunden, Zeitleiste, Tonspuren und eingebettete Untertitel. Auf **Zeitleiste** mit Links/Rechts das Ziel in 10-Sekunden-Schritten ändern und mit OK übernehmen; erst dann wird ein Positionswechsel angefordert. Auf/Ab verwirft das Ziel. Während eines laufenden Positionswechsels sind weitere Sprünge gesperrt. Der FFmpeg-Weg verwendet schnelle Schlüsselbildsprünge, keine garantierte framegenaue Position. Die Bedienelemente werden nach acht Sekunden bei fokussiertem Play/Pause ausgeblendet; Richtungstaste oder OK blendet sie wieder ein. Die Play/Pause-Taste wirkt direkt. Zurück blendet zuerst die Bedienung aus, ein weiterer Druck schließt den Film.

Der gemeinsame SMB-Zugriff liest nur benötigte Bereiche (max. 256 KiB pro Anfrage). FFmpeg erhält einen eigenen seekbaren AVIO-Datenzugriff mit 256-KiB-Lesecache, Apple weiterhin einen AVAssetResourceLoader. Es gibt keinen vollständigen Download, lokalen HTTP-Server oder Zugangsdaten in Medien-URLs. Beim Schließen werden Leseaufträge abgebrochen. FFmpeg-Lesezugriffe haben 35 Sekunden Wartegrenze, der Playerstart 45 Sekunden und Positionswechsel 35 Sekunden. Gewünschter Vorwärtspuffer: Apple 15 Sekunden, FFmpeg 3 Sekunden mit maximalem zeitbasiertem Puffer von 15 Sekunden; dies ist keine harte Begrenzung des gesamten App-Speichers.

**Abhängigkeiten:** KSPlayer 2.3.4 wird als Quelltext mitgeliefert, FFmpegKit 6.1.3 ist exakt gepinnt. Die Versionen gehören zusammen; kein unkontrolliertes Update auf den aktuellen Hauptzweig. Xcode lädt beim ersten Öffnen/Bauen das FFmpegKit-Repository inklusive XCFrameworks aus dem Internet. Der Download kann umfangreich sein. `Package.resolved` hält Version und Commit fest. AMSMB2 bleibt als natives, eingebettetes Framework eingebunden; der frühere Framework-Ladefix bleibt erhalten. Alle nativen Targets verwenden Team **VB36H697U7**.

Die FFmpeg-Integration erweitert die **Filmwiedergabe**. Seit Build 26 folgt auch die Standbildauswahl der Player-Einstellung, maximal 120 Sekunden. TMDB, rekursiver Scan und NAS-Metadatenablage bleiben erhalten. HDR/Dolby Vision, Mehrkanalton, komplexe ASS-Untertitel und Spulverhalten müssen pro Gerät/Datei geprüft werden. Einfacher Untertiteltext und Bilduntertitel werden angezeigt; die eigene Textdarstellung bildet kein vollständiges ASS-Layout ab.

**Prüfstatus:** Syntax-, Projekt- und Paketstrukturprüfungen werden hier ausgeführt. Der tvOS-Compilerlauf, das Laden der FFmpeg-Binaries und Tests auf einem Apple TV benötigen macOS/Xcode und sind hier nicht erfolgt. Es liegt ein Xcode-Quellprojekt vor, kein bereits signiertes Gerätearchiv. Siehe `VALIDATION.md` für die konkreten Prüfungen.

## Aus Build 22: SMB-Wiedergabe in Dateibereichen und Tonprüfung

Der Wiedergabepfad lädt keine vollständige Videodatei mehr herunter. AVFoundation erhält über den Resource Loader die angeforderten SMB-Dateibereiche in maximal 256-KiB-Blöcken. Container-Indizes am Dateiende sind ebenfalls erreichbar. Spulen löst neue Bereichsanfragen aus; beim Verlassen werden ausstehende Anfragen abgebrochen und der Player freigegeben.

Der Player erhält einen gewünschten Vorwärtspuffer von 20 Sekunden. AVFoundation steuert die benötigten Bereichsanfragen und deren Abbruch auch beim Spulen; der Loader erzwingt keine feste Vorladegrenze. Dies ist kein garantiertes Byte- oder Speicherlimit; Container, Bitrate und AVFoundation beeinflussen den tatsächlichen Puffer. Der bisherige vollständige Downloadpfad wurde entfernt. Alte Playback-Cachedateien werden in dieser Version nicht mehr verwendet.

Bei jedem Wiedergabestart wird ein Tonbericht mit Dateipfad, erkannten Tonspuren, Codec-Kennung und der von AVFoundation gemeldeten Abspielbarkeit erstellt. Nach Rückkehr zur Galerie im Kontextmenü einer Filmkachel **Tonbericht der letzten Wiedergabe** wählen. Der Bericht betrifft immer die zuletzt gestartete Datei und erscheint auch in der Xcode-Konsole. Die App setzt keine Stummschaltung und keine Lautstärke auf null; sie enthält keine zusätzlichen Audiodecoder. Für eine konkrete Diagnose werden der Bericht einer betroffenen Datei und ein Vergleich mit einer funktionierenden Datei benötigt.

Standbildauswahl (120 Sekunden), Bildspeicherbegrenzung, Editorabsicherung und Framework-Ladefix bleiben enthalten. Hier sind Syntax- und Strukturprüfungen möglich; Xcode-Kompilierung, NAS-Streaming, Start/Fortsetzen, langes Pausieren, Spulen vor/zurück, Dateiende, Netzwerkabbruch und wiederholtes Schließen/Öffnen müssen auf Apple TV geprüft werden. Codec-Unterstützung bleibt die von AVPlayer; keine zusätzlichen MKV-/AVI-Decoder.

## Aus Build 21: Stabilität beim Bearbeiten und 2-Minuten-Standbildvorschau

Bilder werden vor dem Dekodieren auf maximal 1280 Pixel Kantenlänge reduziert. Ein auf 24 MB / 24 Einträge begrenzter, durch das System verwerfbarer Bildcache verhindert wiederholtes Laden bei jeder Editoraktualisierung. Der Editor hält nur sein aktuelles Vorschaubild. Auch NAS- und TMDB-Bilder werden vor der JPEG-Konvertierung reduziert.

Während Onlineabfragen bleiben Texteingaben und die Fokushierarchie aktiv; konkurrierende Aktionen werden gesperrt. Doppelte Speicher- und Suchaktionen werden abgefangen, Suchaufgaben beim Schließen abgebrochen. Eine begonnene NAS-Speicherung darf weiterhin vollständig abschließen.

Die Standbildauswahl umfasst die ersten **120 Sekunden** (bei kürzeren Videos deren Laufzeit). Die Grenze gilt für Wiedergabe, Vor-/Zurückspringen und Bildübernahme.

Dies sind vorbeugende Korrekturen für mögliche Speicher- und Fokusprobleme. Ohne Geräte-Absturzbericht ist die Ursache des gemeldeten Absturzes nicht bestätigt. Geprüft werden muss auf Apple TV: Editor mehrfach öffnen/schließen, Titel/Jahr/Beschreibung eingeben, TMDB-Suche, großes NAS-Bild, Standbild, Speichern und Abbrechen. Bei erneuter Beendigung den vollständigen .ips-Absturzbericht aus Xcode Devices and Simulators / Device Logs bereitstellen (einschließlich Exception Type und Backtrace; bei Speicherabbruch JetsamEvent).

Der Framework-Ladefix aus Build 20 und der unbegrenzte Scan aus Build 18 bleiben erhalten. Es wird also bereits die gesamte Bibliothek statt nur 200 Dateien verarbeitet.

## Neu in Build 20: AMSMB2 beim Start auf Apple TV laden

Der Installationsname des dynamischen AMSMB2-Frameworks ist in Debug und Release ausdrücklich auf `@rpath/$(EXECUTABLE_PATH)` gesetzt, die Basis auf `@rpath`. Die App lädt es damit aus ihrem eingebetteten Frameworks-Verzeichnis statt über den absoluten Pfad `/Library/Frameworks/AMSMB2.framework/AMSMB2`. Die vorhandene Embed-Frameworks-Phase mit CodeSignOnCopy und die App-Runpaths bleiben aktiv. Der Projektgenerator enthält dieselbe Korrektur.

Das neue ZIP separat entpacken und dessen Projekt öffnen. In Xcode einmal **Product → Clean Build Folder** wählen, dann mit Scheme **VideoAtNAS** und dem Apple TV als Ziel erneut starten. Die App muss für diesen Schritt nicht gelöscht werden. Hier wurden Projektstruktur und Einstellungen geprüft; ein Xcode-Build und Gerätetest stehen aus.

## Aus Build 19: Fortschritt des gesamten Abgleichs

Der Status zeigt jeden Film mit Position/Gesamtzahl und dem aktuellen Schritt: NAS-Metadaten, TMDB-Suche, Filmdetails, Bildabruf, NAS-Speicherung und lokaler Bildcache. Abschließend erscheinen eigene Meldungen für Sortieren und Speichern des Katalogs. Bisher wurde der Zähler nur bei einer neuen TMDB-Suche aktualisiert und blieb beim Verarbeiten bereits zugeordneter Filme auf dieser Nummer stehen. Auch die rekursive Dateisuche zählt nun alle Funde im aktuellen Lauf, einschließlich bereits katalogisierter Dateien.

Die Übersicht der Metadatenordner wird einmal pro Scan geladen statt erneut für jede Datei. Die einzelnen Filmrevisionen werden weiterhin vom NAS gelesen. Änderungen an der Verzeichnisübersicht während eines Scans werden beim nächsten Scan erfasst. Interaktives Speichern prüft den aktuellen NAS-Stand weiterhin mit einer frischen Übersicht. Der Abgleichbericht nennt Dateien mit einer Verarbeitungsdauer ab zehn Sekunden; diese umfasst alle Schritte für die jeweilige Datei. Die Änderung beseitigt vermeidbare Verzeichnisabfragen; eine bestimmte Laufzeitverbesserung ist ohne NAS-Test nicht zugesichert.

## Aus Build 18: Automatischer Abgleich ohne Dateianzahl-Limit

Die bisherige 200-Dateien-Testbegrenzung ist vollständig entfernt. Bei aktivierter automatischer TMDB-Zuordnung werden alle gefundenen Videos einschließlich sämtlicher Unterordner berücksichtigt. Bereits zugeordnete Filme und manuelle Angaben bleiben erhalten; fehlende TMDB-Bilder werden auch jenseits der bisherigen Position 200 ergänzt. Einstellungen und Abgleichbericht zeigen keine Testbegrenzung mehr. Mit **Abgleichen** werden auch bisher wegen des Limits ausgelassene Dateien bearbeitet. Der Vorgang kann weiterhin abgebrochen werden.

Die folgenden Abschnitte dokumentieren frühere Builds; ihre 50-/200-Dateien-Limits gelten ab Build 18 nicht mehr.

## Aus Build 17: Vorschau von Anfang an in voller Größe

Die Standbildauswahl reserviert bereits beim Öffnen einen 490 Punkte hohen Bereich. Player und Standbild erhalten darin dieselbe ausdrücklich berechnete 16:9-Fläche. Die Größe hängt nicht mehr davon ab, ob bereits ein Standbild nach einem Zeitsprung vorliegt. Das Seitenverhältnis des Videos bleibt erhalten; abweichende Filmformate erhalten schwarze Ränder. Die 60-Sekunden-Vorschau und das 200-Dateien-Limit bleiben bestehen.

## Aus Build 16: Erscheinungsjahr als Präfix

`yyyy - Titel` wird in der gemeinsamen Titelroutine als Jahr plus Filmtitel erkannt, unabhängig von der Nummerierungsmehrheit im Ordner. Beispiel: `1979 - Alien (eng).mkv` → **Alien**, Jahr **1979**. Das gilt auch für informative Elternordner und die Anzeige bisher gespeicherter Präfixtitel. Das Präfixjahr hat bei dateibasierten Suchvorschlägen Vorrang vor einem zusätzlich angehängten Jahr. Ein ausdrücklich gespeichertes Jahr bleibt vorrangig; nur leere Jahresangaben werden für die Anzeige ergänzt. Originaldateien und gespeicherte Datensätze werden nicht automatisch umgeschrieben. `1917` und `2001 A Space Odyssey` bleiben ohne den Trenner vollständige Filmtitel.

## Aus Build 16: Sichtbares Standbild nach Zeitsprüngen

Nach −5/−1/+1/+5 Sekunden erzeugt die Standbildauswahl ein eigenes dekodiertes Vorschaubild über AVAssetImageGenerator. Dieses bleibt über der Playerfläche sichtbar, bis die Wiedergabe fortgesetzt oder ein neues Bild geladen wird. „Dieses Bild übernehmen“ verwendet exakt dieses Bild und dessen tatsächlichen Zeitstempel. Während des Ladens erscheint eine Fortschrittsanzeige; Fehler werden im Dialog angezeigt. Schließen bricht die Bildanforderung ab. Die bestehende Vorschaugrenze von 60 Sekunden und der TMDB-Testlauf mit 200 Dateien bleiben bestehen.

## Aus Build 15: TMDB-Testlauf mit 200 Dateien

Die automatische TMDB-Zuordnung berücksichtigt jetzt die ersten **200 Videodateien** statt 50, weiterhin sortiert nach vollständigem relativem NAS-Pfad. Bestehende Zuordnungen zählen mit und bleiben erhalten. Fehlende TMDB-Bilder werden ebenfalls innerhalb dieser 200 Positionen ergänzt. Alle Videos werden weiterhin katalogisiert. Der Abgleichbericht zeigt das neue Limit.

## Aus Build 14: Titel anhand der Nachbardateien bereinigen

Pro unmittelbarem Verzeichnis werden die gefundenen Videodateien ausgewertet. Beginnen bei mindestens zwei Videos mehr als 50 % mit `nn - Titel` oder `nn Titel` (zweistellige Zahl), wird dieser Präfix bei allen entsprechend benannten Videos dieses Verzeichnisses ausgeblendet. Beide Muster zählen gemeinsam; Unterordner werden separat bewertet. Dateien ohne Präfix bleiben erhalten. Die bisherigen eindeutigen Präfixregeln gelten weiterhin.

Sprachgruppen wie `(eng)` und `(de)` erscheinen nicht im aus dem Dateinamen abgeleiteten Titel. Das Erscheinungsjahr vor der Dateiendung wird als Jahr übernommen. Beispiel: `12 X-Men II (eng) 2003.mp4` → `X-Men II`, Jahr `2003`, wenn das Verzeichnis überwiegend nummeriert ist. Außerhalb eines solchen Verzeichnisses bleibt z. B. `12 Monkeys` erhalten. Die bereinigten Titel gelten in allen Ansichten, bei Sortierung und Suchvorschlägen. Übergeordnete Ordner ergänzen weiterhin uneindeutige Dateinamen.

Die Auswertung erfolgt beim Laden des vorhandenen Katalogs ohne erneuten Scan und nach vollständiger Dateisuche. Ein neuer Abgleich berücksichtigt hinzugefügte oder entfernte Dateien. Die NAS-Dateinamen und gespeicherten manuellen/Online-Metadaten werden nicht umgeschrieben. Bei gespeicherten Titeln wird ein zusätzlicher, durch die Mehrheitsregel erkannter Präfix nur entfernt, wenn seine Nummer zur Dateinummer passt.

## Aus Build 14: Nummerierung mit Leerzeichen entfernen

Die Screenshots zeigten bisher nicht erfasste Präfixe wie **02 X-Men II**, **02 Die Lange Nacht** und **03 Sir Quickly Und Die Frauen**. Die Titelaufbereitung entfernt jetzt auch zweistellige, mit Null beginnende Nummern (00–09), denen nur Leerraum folgt. Punkte und Unterstriche aus Dateinamen werden vor einer zusätzlichen Bereinigung normalisiert. Bereits unterstützte Präfixe mit Klammern oder expliziten Trennzeichen bleiben unterstützt. Echte Zahlentitel wie **12 Monkeys**, **1917** oder **2001 A Space Odyssey** bleiben erhalten; nicht mit Null beginnende Zahlen ohne Trennzeichen werden nicht pauschal gelöscht.

Alle Filme, Ordner, Weitersehen, die Detailüberschrift und die Standbildvorschau verwenden dieselbe berechnete Anzeigebezeichnung. Bibliothekssuche und alphabetische Sortierung (auch beim Laden eines alten Katalogs) verwenden den bereinigten Titel. Die Vorschläge für die manuelle und automatische TMDB-Suche werden ebenfalls bereinigt, einschließlich relevanter Elternverzeichnisse. Vorhandene gespeicherte Metadatentitel werden nur für Anzeige/Suchvorschlag aufbereitet und nicht auf dem NAS überschrieben. Dateinamen bleiben unverändert.

Nach Installation sind bestehende Titel sofort bereinigt. **Abgleichen** startet neue automatische TMDB-Versuche mit den bereinigten Dateititeln. Die Begrenzung liegt ab Build 15 bei den ersten 200 Dateien; darüber hinaus bitte Details bearbeiten → TMDB-Suche verwenden. Bestehende Zuordnungen und manuelle Angaben werden weiterhin beibehalten. Die Regel verbessert die Suchbegriffe, garantiert jedoch keinen TMDB-Treffer oder eine eindeutige Zuordnung.

## Aus Build 12: Standbild auswählen und TMDB-Suchhinweise

**Details bearbeiten → Standbild aus Video** öffnet eine bewegte Vorschau der ersten 60 Sekunden (bei kürzeren Videos bis zum Filmende). Play/Pause funktioniert auch über die Fernbedienung; die Schaltflächen −5/−1/+1/+5 Sekunden ermöglichen die Auswahl einer Szene. **Dieses Bild übernehmen** erzeugt ein JPEG des gewählten Zeitpunkts und übernimmt es in den Editor. Erst **Speichern** sichert es wie die übrigen Bilder revisionsbasiert auf dem NAS. Abbrechen verwirft die Auswahl. Die Dateiquelle wird dabei nicht verändert.

Die Vorschau unterstützt zunächst MP4, M4V und MOV mit von AVFoundation unterstützten Codecs. MKV/AVI/WMV bleiben hiervon ausgeschlossen. Über einen AVAssetResourceLoader werden gezielte SMB-Bytebereiche gelesen, auch Containerinformationen am Dateiende. Es wird kein vollständiger Wiedergabedownload vorausgesetzt oder im lokalen Playback-Cache angelegt. Wiedergabe und auswählbare Bildzeit sind auf 120 Sekunden begrenzt. Diese Zeitgrenze ist keine exakte Netzwerk-Bytegrenze: AVFoundation kann Containerdaten, Schlüsselbilder und Pufferdaten zusätzlich anfordern. Ein Gesamtlimit von 256 MiB pro geöffnetem Vorschaudialog verhindert unbegrenzte Transfers; bei Überschreitung erscheint ein Fehler. Schließen stoppt weitere Leseanforderungen; ein bereits laufender SMB-Block kann noch zu Ende gelesen werden. Für sehr hohe Bitraten oder problematische Container bitte Online-/NAS-Bild verwenden.

**Manuelle TMDB-Suche:** Es wird ausschließlich der eingegebene Titel gesendet, ohne Jahresparameter oder nachträglichen Jahresfilter. Das aus Dateiname/Ordner erkannte Jahr ist ausdrücklich nur ein Hinweis. Bis zu drei erste Treffer in TMDB-Reihenfolge werden mit Titel, Jahr und Beschreibung angeboten; die Auswahl übernimmt deren Metadaten und verfügbares Bild in den Editor. Suchstatus, leere Trefferliste und API-/Verbindungsfehler sind jetzt getrennt sichtbar. Mit der Eingabetaste kann die Suche ebenfalls ausgelöst werden.

**Automatischer Abgleich:** Das erkannte Jahr wird weiterhin zur sicheren Zuordnung geprüft. Gibt es nur passende Titel mit abweichendem Jahr, nennt der Abgleichbericht bis zu drei solche Kandidaten und verweist auf die manuelle Suche ohne Jahresfilter. Es wird kein unsicherer Treffer automatisch gespeichert.

## Aus Build 11: einheitliche Filmgalerie

Alle Filme, Ordner und Weitersehen verwenden dasselbe Raster mit zwei Spalten. Filmtitel erscheinen mit 20 statt 25 Punkten, Zusatzangaben mit 17 statt 20 Punkten. Titel können zwei Zeilen belegen. Explizite Nummerierungspräfixe wie (01), 02 - oder 03_ werden für Anzeige und dateibasierte Suchvorschläge entfernt. Gespeicherte Titel und Dateien werden nicht verändert. Numerische Titel wie 1917, 2001 A Space Odyssey und 12 Monkeys bleiben erhalten. Die Navigation am rechten und unteren Rasterrand berücksichtigt weiterhin zwei Spalten.

## Aus Build 10: Sprachzusätze aus Dateititeln entfernen

Dateinamen wie `Brothers_(ger_2024).mkv`, `Bridge_of_Spies_(ger_2015).mkv` oder `Constantine_(ger)_2005.mp4` werden als **Brothers**, **Bridge of Spies** und **Constantine** angezeigt. Die Jahreszahl bleibt erhalten. Technische Sprachzusätze in runden/eckigen Klammern werden auch dann erkannt, wenn die Jahreszahl- oder Codec-Aufbereitung nur noch einen offenen Rest wie `(ger` übrig lässt. Das gilt ebenfalls für Suchvorschläge aus übergeordneten Ordnern. Vollständige Titelklammern wie `(Director's Cut)` und Wörter wie `German` innerhalb eines normalen Titels bleiben erhalten.

Die Kacheln und automatischen/manuellen TMDB-Suchvorschläge verwenden dieselbe bereinigte Ableitung. Die Dateien auf dem NAS, manuell gespeicherte Titel und bereits zugeordnete Online-Titel bleiben unverändert. Der bereinigte Fallback-Titel erscheint nach Installation beim erneuten Anzeigen des Katalogs; ein neuer NAS-Scan ist dafür nicht erforderlich. Ein weiterer Abgleich kann bislang fehlgeschlagene Zuordnungen erneut versuchen, ab Build 15 mit der 200-Dateien-Begrenzung.

## Aus Build 9: TMDB-Testbegrenzung auf 50 Videodateien

Pro Abgleich werden nur die ersten **50 Videodateien**, aufsteigend nach vollständigem relativem NAS-Pfad, für automatische TMDB-Abfragen berücksichtigt. Diese feste Reihenfolge ist unabhängig von der Reihenfolge, in der das NAS die Dateien liefert. Bereits zugeordnete Filme zählen zu diesen 50 Positionen; bei erneutem Abgleich werden nicht automatisch die nächsten 50 bearbeitet. Auch die automatische Ergänzung fehlender TMDB-Bilder bleibt auf diese 50 Dateien beschränkt. Die Begrenzung bezieht sich auf Videodateien, nicht auf die Anzahl der HTTP-Anfragen oder TMDB-Suchergebnisse.

Alle Videos einschließlich sämtlicher Unterordner werden weiterhin katalogisiert. Vorhandene Metadaten und Bilder werden für alle Dateien vom NAS geladen. Für Dateien ab Position 51 weist der Abgleichbericht die automatische TMDB-Abfrage als wegen der Testbegrenzung übersprungen aus und nennt die Gesamtanzahl. Die manuelle Suche über Details bearbeiten bleibt uneingeschränkt. Die Einstellungen zeigen die aktive Begrenzung an.

## Aus Build 8: Fokus auf Abspielen und Details bearbeiten

Die beiden Detailknöpfe haben eindeutige Fokusziele pro Film. Ein Klick auf eine Filmkachel führt direkt zu Abspielen/Fortsetzen. Am rechten Rand des Filmrasters führt Rechts ebenfalls zu Abspielen. In den Details führt Abwärts zu Details bearbeiten und Aufwärts zurück zu Abspielen; Links führt zur zugehörigen Filmkachel. Nach Schließen des Editors oder Players wird der zugehörige Detailknopf wieder als Fokusziel gesetzt. Ein erneuter Klick auf die bereits ausgewählte Kachel veröffentlicht die Filmauswahl nicht erneut.

Die Meldung für eine von AVPlayer nicht abspielbare Datei nennt jetzt den Dateipfad und erklärt, dass TMDB-Metadaten und Onlinebilder unabhängig davon bearbeitet werden können. Diese Meldung entsteht ausschließlich im Wiedergabepfad, nicht bei der TMDB-Zuordnung.

Der tatsächliche Fokusablauf muss noch auf Apple TV geprüft werden.

## Aus Build 7: Fokus beim Abgleichbericht

Der Berichtknopf besitzt jetzt ein eigenes Fokusziel und die Statuszeile einen eigenen Fokusbereich. Aus der letzten Filmreihe führt Abwärts zum Bericht, Aufwärts zurück zum ausgewählten sichtbaren Film. Der Berichtdialog erhält einen eigenen Fokus für den scrollbaren Inhalt und den Schließen-Knopf. Nach dem Schließen oder Zurück kehrt der Fokus zum Berichtknopf zurück. Ein noch ausstehender Ordner-Fokusauftrag darf bei geöffnetem Bericht nicht in die Bibliothek greifen. Unveränderte Filmauswahl wird nicht erneut veröffentlicht.

Diese Änderung ist statisch geprüft; die Bestätigung des Verhaltens auf Apple TV steht aus.

## Aus Build 6: TMDB-Zuordnung und Suchnavigation

Die Automatik sucht einen eindeutigen passenden Film innerhalb aller gelieferten Treffer, statt eine insgesamt einzige Antwort zu verlangen. Titelnummern wie „02 -“ werden entfernt; „Tuerme“ und „Türme“ werden beim Vergleich gleich behandelt. Ein übergeordneter Ordner kann einen Reihentitel ergänzen. Titel und gegebenenfalls Jahr müssen weiterhin passen; mehrere passende TMDB-IDs werden nicht automatisch übernommen. Bis zu fünf Ergebnisseiten pro Suchbegriff werden vollständig geprüft; breitere Suchen benötigen manuelle Auswahl.

Der Token wird beim Speichern aktivierter Automatik sowie vor dem Scan über den TMDB-Konfigurationsendpunkt geprüft. Die App erwartet den langen API Read Access Token. Onlinefehler verhindern nicht mehr den NAS-Dateiabgleich. Ein **Abgleichbericht** in der unteren Leiste zeigt Suchbegriffe und Ergebnisse je Film sowie Zugangs-, Bild- und Schreibfehler. Er bleibt bis zum nächsten Scan beziehungsweise App-Neustart verfügbar. Eigene Angaben und vorhandene Zuordnungen bleiben erhalten; leere Datensätze ohne eigene Angaben werden erneut gesucht. Fehlende Bilder bestehender TMDB-Zuordnungen werden erneut abgerufen.

In der Bibliothek führt Pfeil unten vom Suchfeld zum ersten Film, links zu den Ansichtsbuttons. In der TMDB-Suche wird nach dem Suchlauf der erste Treffer fokussiert. Auf/Ab navigiert durch die Liste; links führt zum Suchfeld und rechts zum Suchbutton. Die Liste scrollt zum fokussierten Treffer.

## Ordnernavigation

Die Ordner besitzen eine eigene scrollbare native Liste mit expliziten Fokuszielen. Beim Öffnen der Ordneransicht und eines Unterordners wird der erste Unterordner fokussiert, bei einem Blattordner das erste Video. Mit Auf/Ab durch die Ordner scrollen und per Klick öffnen. Rechts gelangt man zur Filmgalerie; „Übergeordneter Ordner“ führt zurück. Die Galerie zeigt in dieser Ansicht zwei Spalten. Die Suche wird beim Ordnerwechsel geleert. Sichtbar sind weiterhin nur Ordner mit katalogisierten Videos.

## Native Xcode-Targets

Die SMB-Unterstützung wird direkt durch drei native Targets in derselben Xcode-Projektdatei gebaut:

1. **SMB2Core**: 55 C-Dateien als statische Bibliothek.
2. **AMSMB2**: 11 Swift-Dateien als dynamisches Framework, mit expliziter Abhängigkeit von SMB2Core.
3. **VideoAtNAS**: App mit expliziter Abhängigkeit von AMSMB2, verknüpftem und signiert eingebettetem Framework.

Die Header-Suchpfade und die vorhandene SMB2-Moduldefinition sind für die Swift-Targets ausdrücklich eingetragen. Der Build verwendet keine Swift-Paketreferenzen. Die mitgelieferten Paketmanifeste bleiben nur als Herkunftsdokumentation erhalten.

Das ZIP entpackt sich in einen eigenen Ordner **VideoAtNAS-Build15**. Die dortige **VideoAtNAS.xcodeproj** öffnen. Der Ordner `Vendor` muss neben `Sources` und der Projektdatei liegen. Signierung oder erstmalige Xcode-Einrichtung können weiterhin Internetzugang benötigen.

Zur Diagnose zunächst auf dem Mac im Projektordner:

```bash
bash Scripts/build-smb.sh
```

Dieses Skript prüft zuerst den Import des C-Moduls mit dem Apple-TV-Simulator-SDK und baut anschließend das AMSMB2-Framework samt C-Abhängigkeit. Das Protokoll liegt unter **Build/Build15-smb.log**. Es verbindet sich nicht mit dem NAS und benötigt keine Signierung. Die vollständigen Build-Skripte speichern ihre Protokolle unter **Build/Build15-release.log** beziehungsweise **Build/Build15-simulator.log**. Bei einem Fehler ist die erste Compilerfehlermeldung in diesen Protokollen maßgeblich; die spätere Meldung über ein fehlendes abhängiges Modul kann ein Folgefehler sein.

## Auf dem Apple TV installieren

1. ZIP entpacken und **VideoAtNAS.xcodeproj** in Xcode öffnen.
2. Das **gesamte ZIP einschließlich `Vendor`** verwenden. Xcode lädt zusätzlich FFmpegKit 6.1.3 über Swift Package Manager; den ersten Download abwarten. AMSMB2 **4.0.3** und die zugehörigen libsmb2-Quellen liegen bei und werden über die nativen Framework-/Bibliothek-Targets gebaut.
3. In Xcode unter **Settings → Accounts** mit deinem Apple-Developer-Account anmelden. Für **Debug und Release** ist das Team **VB36H697U7** bereits eingetragen. Die Bundle-ID lautet `de.stephanstumpf.VideoAtNAS`.
4. Apple TV und Mac im selben lokalen Netzwerk verwenden. Das Apple TV unter **Window → Devices and Simulators** mit Xcode koppeln und gegebenenfalls den Entwicklermodus aktivieren.
5. Oben das Scheme **VideoAtNAS** und dein Apple TV auswählen; mit **Run / ⌘R** installieren. Auf dem Startbildschirm heißt die App **Video@NAS**.

Voraussetzung: vollständiges Xcode mit tvOS-SDK, empfohlen Xcode 27.1; Zielsystem tvOS 17 oder neuer. Zum Simulator-Test ein Apple-TV-Simulatorgerät wählen. Der Simulator muss das NAS über das Netzwerk des Macs erreichen können.

Alternativ im Projektverzeichnis:

```bash
bash Scripts/build-release.sh
```

Das Skript prüft zunächst den C-Modulimport mit dem tvOS-SDK, führt die Swift-Kerntests aus und erzeugt ein signiertes Gerätearchiv unter `Build/VideoAtNAS-Build23.xcarchive`. Es installiert die App nicht automatisch. Xcode kann bei der ersten Signierung nach Schlüsselbundzugriff oder Account-Anmeldung fragen.

Ein Simulator-Build ohne Signierung ist möglich mit:

```bash
bash Scripts/build-simulator.sh
```

**Prüfstatus dieser Lieferung:** Swift-Dateien mit einem Swift-Syntaxparser geprüft; Projektdatei mit einem OpenStep-Parser eingelesen und native Target-Abhängigkeiten, Verknüpfungen, Framework-Einbettung, Quelldateizuordnung, Signierung, Plists, Asset-Verweise/Bildgrößen und Shellskripte geprüft. In der Erstellungsumgebung fehlen Xcode, Swift-Compiler und Apple-SDKs. Deshalb wurden hier **kein tvOS-Compilerlauf, kein signiertes App-Archiv und kein Gerätetest** durchgeführt. Die Swift-Kerntests sind beigelegt und werden auf deinem Mac ausgeführt. Ein erfolgreicher Apple-TV-Build wird mit dieser Lieferung nicht behauptet.

## NAS einrichten

Über das Zahnrad Hostname oder IPv4-Adresse **ohne `smb://`** eingeben, beispielsweise `192.168.1.20`. Die Freigabe separat eingeben, beispielsweise `Videos`. Für das gesamte Share den Startordner leer lassen, andernfalls beispielsweise `Filme/Archiv` angeben. Der Scan berücksichtigt alle weiteren Unterordner.

Benutzername und Passwort müssen zum NAS gehören. Benutzername leer bedeutet Gastzugriff. Eine Domäne ist optional. Die Netzwerkfreigabe muss SMB2/3 unterstützen. Die erste Version richtet sich an ein gewöhnliches Heimnetz mit Hostnamen oder IPv4, nicht an IPv6-Literale und Sonderports.

Mit **Verbindung prüfen & speichern** wird die Lesbarkeit des Startordners geprüft. Schreibrechte werden erst beim tatsächlichen Speichern benötigt. Der Verwaltungsordner ist standardmäßig `.VideoAtNAS` im Wurzelverzeichnis der Freigabe. Er kann auf einen anderen share-relativen Pfad geändert werden; sein übergeordnetes Verzeichnis muss zum ersten Scan bereits existieren. Das Umstellen dieses Pfades verschiebt vorhandene Metadaten nicht.

Danach **Abgleichen** wählen. Der erste Scan liest die gesamte Unterordnerstruktur. Verknüpfungen werden nicht verfolgt; versteckte Ordner und Dateien werden ausgelassen. Dateien gleichen Namens in unterschiedlichen Unterordnern bleiben getrennt.

## Galerie und Fernbedienung

- **Alle Filme:** gemeinsame Galerie unabhängig von der Ordnerstruktur.
- **Ordner:** Navigation durch Ordner, die katalogisierte Videodateien enthalten. Die Videos des aktuellen Ordners werden angezeigt.
- **Weitersehen:** lokal gemerkte Abspielpositionen ab zehn Sekunden.
- **Suche:** filtert nach dem angezeigten Titel.
- Beim Navigieren aktualisiert sich die rechte Detailkarte. Dort **Abspielen / Fortsetzen** oder **Details bearbeiten** wählen. Langer Druck auf eine Filmkachel öffnet dieselben Aktionen im Kontextmenü.
- **Info:** Programmversion, App-Icon, Quellenangabe und Hinweise.

## Metadaten und Thumbnails

Die öffentliche Quelle ist **The Movie Database (TMDB)**. Einen eigenen **API Read Access Token** erhältst du über https://www.themoviedb.org/settings/api. Es wird der lange Bearer-/Read-Access-Token benötigt, nicht der kürzere v3-API-Key. Unter Einstellungen hinterlegen; keine Zugangsdaten im Quelltext eintragen.

Über **Details bearbeiten → Onlinebild / Film auf TMDB suchen** einen Titel suchen und einen Treffer auswählen. Deutsche Titel, Beschreibung, Genres und Jahr sowie ein Hintergrundbild (ersatzweise Poster) werden in den Dialog übernommen. Erst **Speichern** schreibt sie auf das NAS. **Abbrechen** verwirft den Entwurf.

Die optionale automatische Zuordnung ist zunächst ausgeschaltet. Nach Aktivierung und erneutem **Abgleichen** werden passende Titel gesucht. Einzelheiten und Fehler stehen im **Abgleichbericht**. Die Automatik berücksichtigt normalisierte Titel, Jahr und ergänzenden Ordnerkontext. Bestehende eigene Angaben werden nicht überschrieben. Fehlgeschlagene Onlineabrufe werden protokolliert; der NAS-Dateiabgleich läuft weiter.


Du kannst Titel, Jahr, Genre und Beschreibung bearbeiten. Bildalternativen:

- **Standbild aus Video:** Aus den ersten 120 Sekunden einer Apple-kompatiblen MP4/M4V/MOV-Datei wählen. Nur benötigte Videobereiche werden über SMB geladen; kein vollständiger Download.
- **Bild vom NAS wählen:** share-relativen Pfad einer JPEG-/PNG-Datei eingeben, beispielsweise `Bilder/cover.jpg`. Build 14 besitzt hierfür noch keinen grafischen Dateiauswahldialog.

Ohne zugeordnetes Onlinebild oder manuell erzeugtes/gewähltes Bild zeigt die Galerie eine gestaltete Platzhalterkachel. Der Scan lädt nicht jedes Video vollständig zur automatischen Standbilderzeugung herunter.

## Speichern nach dem Prinzip von mp3EditPlayer

Wie bei mp3EditPlayer gibt es eine dauerhafte Quelle und einen lokalen SQLite-Anzeigekatalog. Der Programmstart verwendet ausschließlich den gespeicherten Katalog und löst keinen automatischen NAS-Scan aus. Bilder werden lokal zwischengespeichert.

Der Unterschied: mp3EditPlayer schreibt ID3-Tags und Cover direkt in MP3-Dateien. **Video@NAS ändert keine Videodateien.** Formatübergreifende Filminformationen und Bilder liegen getrennt davon im Verwaltungsordner des NAS.

Dessen Aufbau:

```
.VideoAtNAS/
  <SHA256 von Host/Freigabe/Startordner>/
    <SHA256 des vollständigen share-relativen Videopfads>/
      <Revision>-<UUID>.json
      <UUID>.jpg
```

JSON enthält Schema-Version, NAS-/Pfadzuordnung, Onlinewerte, eigene Angaben, TMDB-ID, Bildpfad, Bildquelle und Änderungszeit. Die eigenen Angaben gelten als vollständiger manueller Datensatz und haben Vorrang vor den Onlinewerten. Die Videolaufzeit wird aus dem Video gelesen, nicht von TMDB übernommen.

Ein Speichervorgang schreibt zunächst eine temporäre Datei in denselben NAS-Ordner, liest sie zur Byteprüfung zurück und benennt sie anschließend in einen eindeutigen Revisionsnamen um. Vorherige Revisionen werden nicht gelöscht. Wenn ein neues Bild vorliegt, wird der Film-Datensatz erst veröffentlicht, nachdem dieses Bild vollständig gespeichert wurde. Ein fehlgeschlagener Onlinebildabruf verhindert nicht die Übernahme der Textmetadaten und wird beim nächsten Abgleich erneut versucht. Bei vorher erkennbarem Bearbeitungskonflikt wird das Speichern mit einem Hinweis abgebrochen. Build 14 besitzt keine verteilte Sperre für exakt gleichzeitige Schreibvorgänge mehrerer Geräte; bei solchen Vorgängen entscheidet die Reihenfolge der Revisionsnamen. Wiederherstellung älterer Revisionen hat noch keine eigene Oberfläche.

Wenn das Schreiben auf das NAS scheitert, bleibt der Editor mit den Eingaben geöffnet. Ist nur die nachfolgende lokale Aktualisierung fehlgeschlagen, wird der erfolgreiche NAS-Speichervorgang ausdrücklich genannt. Ein erneuter Abgleich stellt den lokalen Katalog wieder her.

Der NAS-Abgleich vergleicht Dateigröße und Änderungszeit, übernimmt die bestehende Laufzeit nur für unveränderte Dateien und liest die auf dem NAS verfügbaren Metadaten neu. Nur ein vollständig erfolgreicher Abgleich ersetzt den lokalen Katalog und entfernt nicht mehr gefundene Einträge. Bei Fehler oder Abbruch bleibt der vorherige Katalog erhalten; bereits geschriebene NAS-Revisionen bleiben gültig.

## Videowiedergabe in Build 23

**SMB-Streaming ab Build 22:** AVPlayer erhält die angeforderten Dateibereiche in maximal 256-KiB-Blöcken. Ein vollständiger Download vor Wiedergabestart entfällt. Zum Spulen lädt der Player Bereiche an der neuen Position.

Katalogisiert werden MP4, M4V, MOV, MKV, AVI, MPG, MPEG, TS, M2TS, WMV und WebM. Apple unterstützt seine systemeigenen Container und Codecs, FFmpeg erweitert die Wiedergabe abhängig von den eingebauten Decodern. Eine Dateiendung allein garantiert keine Abspielbarkeit. Es gibt keine NAS-Transkodierung und keine separate Online-Untertitelsuche; eingebettete Ton- und Untertitelspuren sind über die gemeinsame Oberfläche auswählbar. Die genaue Funktion hängt von Datei und gewähltem Player ab.

Die Abspielposition wird auf diesem Apple TV alle 30 Sekunden sowie beim Verlassen des Players gespeichert. Bei vollständig beendetem Video wird sie zurückgesetzt. Ein Neustart des Geräts oder ein Cache-Verlust kann die zuletzt lokal gespeicherte Position verlieren.

## tvOS-Speicher

Der SQLite-Katalog und Bilder liegen in `Caches/VideoAtNAS` innerhalb des App-Containers; frühere Builds speicherten vollständige Wiedergabedateien im Unterordner `Playback`. Build 22 verwendet diese nicht mehr. tvOS darf Cache-Dateien entfernen. Daher sind bearbeitete Filmangaben und Bilder dauerhaft auf dem NAS gespeichert. Nach einer Cache-Bereinigung **Abgleichen** wählen. Nicht auf das NAS geschrieben werden die Abspielpositionen; diese sind in Build 14 gerätebezogen.

Verbindungseinstellungen und Playerauswahl liegen in UserDefaults. NAS-Passwort und TMDB-Token werden im Schlüsselbund abgelegt. Keine Analyse-, Tracking- oder Werbedienste sind eingebaut. Bei einer TMDB-Suche werden Suchbegriff und API-Token an TMDB gesendet, Bildabrufe erfolgen über dessen Bildserver.

## Dateien im Projekt

- `Sources/`: vollständiger Swift-Quelltext.
- `Resources/Assets.xcassets`: tvOS-App-Icon in zwei Ebenen, kleine und große Größen, Top-Shelf-Bilder sowie In-App-Logo und offizielles TMDB-Logo.
- `Resources/PrivacyInfo.xcprivacy`: verwendete Required-Reason-API-Kategorien.
- `Help.html`: deutschsprachige Kurzbedienung für den Browser auf deinem Mac.
- `Tests/`: Kerntests für Pfadprüfung, manuelle Angaben, JSON und lokale SQLite-Persistenz.
- `Design/`: Icon-Master und Entstehungsnotiz; die UI-Entwürfe sind Gestaltungsvorlagen, keine Laufzeit-Screenshots.

## Quellen und Lizenzen

KSPlayer 2.3.4: https://github.com/kingslay/KSPlayer/tree/2.3.4 — Quelltext unter GPL-3.0, Lizenz im Vendor-Verzeichnis und unter `Licenses/KSPlayer-GPL-3.0.txt`. Der originale Paketmanifesttext und die dokumentierte Anpassung liegen bei; `Vendor/KSPlayer-PROVENANCE.json` enthält Herkunft und SHA-256-Prüfsummen. Die App verwendet direkt KSMEPlayer, keine globale Umschaltung der KSPlayer-Standardengine.

FFmpegKit 6.1.3 von kingslay: https://github.com/kingslay/FFmpegKit/tree/6.1.3 — nicht das eingestellte arthenica/ffmpeg-kit-Paket. Xcode lädt den gepinnten Quell-/Binärstand. Upstream-Lizenz (GPL-3.0), README und Paketmanifest liegen unter `Licenses/FFmpegKit-*`. Weitere Komponenten haben eigene Lizenzbedingungen. Die Lieferung ist für deinen Entwicklungs-/Gerätetest; eine spätere öffentliche Verteilung muss die tatsächlich eingebundenen Lizenzen berücksichtigen.


AMSMB2: https://github.com/amosavian/AMSMB2/tree/4.0.3 — als mitgeliefertes natives dynamisches Framework eingebunden; die C-Bibliothek wird durch das native Target SMB2Core gebaut. Dessen LICENSE sowie der Lizenztext von libsmb2 liegen unter `Licenses/`. Alle benötigten Laufzeitquellen liegen unter `Vendor/AMSMB2`, einschließlich des exakt zu AMSMB2 4.0.3 gehörenden libsmb2-Commits `aff9fa6ba9f41cfd3c15d184554601ec3f6d8d03`. Die Paketmanifeste aus den früheren Integrationsvarianten liegen nur zur Dokumentation bei; der aktuelle Xcode-Build verwendet sie nicht. Die Laufzeitquellen von AMSMB2 und libsmb2 sind unverändert; `Vendor/PROVENANCE.json` dokumentiert Herkunft und Dateiprüfsummen. Für eine spätere öffentliche Distribution Lizenzanforderungen und Abhängigkeiten erneut prüfen.

TMDB: https://developer.themoviedb.org/docs/faq — nichtkommerzielle API-Nutzung mit Quellenkennzeichnung; kommerzielle Nutzung erfordert eine entsprechende Vereinbarung. Das offizielle Logo ist unverändert übernommen und im Infofenster sichtbar.

> This product uses the TMDB API but is not endorsed or certified by TMDB.

Icon- und Top-Shelf-Struktur: https://developer.apple.com/library/archive/documentation/Xcode/Reference/xcode_ref-Asset_Catalog_Format/BrandAssetsType.html