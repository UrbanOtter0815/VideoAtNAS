import SwiftUI

@MainActor
struct SettingsView: View {
    @EnvironmentObject var model: LibraryModel
    @Environment(\.dismiss) private var dismiss
    @State private var settings = NASSettings()
    @State private var password = ""
    @State private var token = ""
    @State private var problem: String?
    @AppStorage(PlaybackChoice.defaultsKey) private var playbackChoice = PlaybackChoice.automatic.rawValue
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Video@NAS · Einstellungen").font(.largeTitle)
            ScrollView {
                VStack(alignment: .leading, spacing: 25) {
                    Text("Wiedergabe").font(.title2)
                    Picker("Player", selection: $playbackChoice) {
                        ForEach(PlaybackChoice.allCases) { choice in Text(choice.label).tag(choice.rawValue) }
                    }
                    Text("Automatisch: MP4/M4V/MOV zunächst mit Apple öffnen; bei einem Startfehler FFmpeg verwenden. Andere Formate direkt mit FFmpeg öffnen. Apple oder FFmpeg verwendet immer den gewählten Player. Während eines laufenden Films erfolgt kein automatischer Wechsel.").font(.system(size: 22)).foregroundStyle(.secondary)
                    Text("Die Playerauswahl wird sofort auf diesem Apple TV gespeichert und gilt ab dem nächsten geöffneten Film.").font(.system(size: 20)).foregroundStyle(.secondary)
                    Divider()
                    Text("Bibliothek pflegen").font(.title2)
                    Button("Bibliothek abgleichen") { model.startScan() }
                        .disabled(model.busy || !model.settings.isConfigured || settings != model.settings)
                    Text("Vollständiger rekursiver Abgleich einschließlich Bereinigung verwaister NAS-Metadaten und Bilder. Der schnelle Ordnerscan arbeitet unabhängig davon nur beim Öffnen eines Ordners.")
                        .font(.system(size: 20)).foregroundStyle(.secondary)
                    Button("Cleanup Metadaten") { model.startMetadataCleanup() }
                        .disabled(model.busy || !model.settings.isConfigured || settings != model.settings)
                    Text("Durchsucht die gespeicherte NAS-Verbindung vollständig nach neuen und entfernten Videos. Löscht anschließend verwaiste Filminformationen einschließlich ihrer Bilder und Revisionen. Bei einem unvollständigen Scan wird nichts gelöscht. Umbenannte Dateien werden als neu erkannt; alte manuelle Angaben werden nicht übertragen. Änderungen der NAS-Einstellungen bitte zuerst speichern.")
                        .font(.system(size: 20)).foregroundStyle(.secondary)
                    if model.busy { Text(model.status).font(.system(size: 20)); ProgressView() }
                    if model.scanning { Button("Abgleich / Cleanup abbrechen") { model.stopScan() } }
                    if !model.cleanupReport.isEmpty { Text(model.cleanupReport).font(.system(size: 20)).foregroundStyle(.secondary) }
                    Divider()
                    Text("NAS-Verbindung").font(.title2)
                    HStack {
                        TextField("Host / IPv4, z. B. 192.168.1.20", text: $settings.host).textInputAutocapitalization(.never).autocorrectionDisabled()
                        TextField("Freigabe, z. B. Videos", text: $settings.share).textInputAutocapitalization(.never).autocorrectionDisabled()
                    }
                    TextField("Startordner (leer = gesamte Freigabe)", text: $settings.root).textInputAutocapitalization(.never).autocorrectionDisabled()
                    HStack {
                        TextField("Benutzername (leer = Gast)", text: $settings.username).textInputAutocapitalization(.never).autocorrectionDisabled()
                        SecureField("NAS-Passwort", text: $password)
                    }
                    TextField("Domäne (optional)", text: $settings.domain).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Verwaltungsordner", text: $settings.metadataFolder).textInputAutocapitalization(.never).autocorrectionDisabled()
                    Text("Der Scan liest alle Unterordner. Zum Bearbeiten benötigt der Verwaltungsordner Schreibrechte; Videos werden nicht verändert.").font(.system(size: 22)).foregroundStyle(.secondary)
                    Divider()
                    Text("Online-Filminformationen · TMDB").font(.title2)
                    SecureField("TMDB API Read Access Token", text: $token)
                    Toggle("Eindeutige Titel beim Abgleich automatisch zuordnen", isOn: $settings.autoMetadata)
                    Text("Automatische TMDB-Zuordnung für alle gefundenen Videos einschließlich aller Unterordner. Bestehende Zuordnungen und eigene Angaben bleiben erhalten.").font(.system(size: 22)).foregroundStyle(.secondary)
                    Text("Automatik übernimmt einen eindeutig passenden Titel aus den Suchergebnissen; Nummern, Umlaute und übergeordnete Ordner werden berücksichtigt. Andere Filme lassen sich über Details bearbeiten zuordnen. Onlinezuordnung lädt Daten aus dem Internet und speichert sie auf deinem NAS.").font(.system(size: 22)).foregroundStyle(.secondary)
                    Text("Passwort und Token werden im Schlüsselbund gespeichert. Einen Token erhältst du unter themoviedb.org → Konto → Einstellungen → API.").font(.system(size: 22)).foregroundStyle(.secondary)
                    if let problem { Text(problem).foregroundStyle(.orange) }
                }.padding(20)
            }
            HStack {
                Button("Abbrechen") { dismiss() }
                Spacer()
                if model.busy { ProgressView() }
                Button("Verbindung prüfen & speichern") {
                    Task {
                        if await model.configure(settings, password: password, token: token) { dismiss() }
                        else { problem = model.error; model.error = nil }
                    }
                }
            }.disabled(model.busy)
        }.padding(60).interactiveDismissDisabled(model.busy)
        .onAppear { settings = model.settings; password = Secrets.read("nas:" + settings.identity); token = Secrets.read("tmdb") }
    }
}
@MainActor
struct AboutView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(spacing: 24) {
            Image("BrandMark").resizable().scaledToFit().frame(width: 280, height: 168)
            Text("Video@NAS").font(.largeTitle.bold())
            Text("Version 1.0 · Build 53\nStephan Stumpf in 2026").multilineTextAlignment(.center)
            Text("Deine Filme. Dein NAS. Dein Kino.").foregroundStyle(.cyan)
            Text("NAS rekursiv abgleichen · Filme zuordnen · Details bearbeiten\nSMB-Streaming · Apple oder FFmpeg\nGemeinsame Bedienung für beide Player.").multilineTextAlignment(.center).foregroundStyle(.secondary)
            Image("TMDBLogo").resizable().scaledToFit().frame(width: 180, height: 70)
            Text("This product uses the TMDB API but is not endorsed or certified by TMDB.").font(.system(size: 20)).multilineTextAlignment(.center)
            Text("SMB: AMSMB2 / libsmb2 (LGPL-2.1).\nFFmpeg-Wiedergabe: KSPlayer 2.3.4 (GPL-3.0) / FFmpegKit 6.1.3.\nLizenzhinweise und ausführliche Hilfe im Projektordner.").font(.system(size: 20)).multilineTextAlignment(.center).foregroundStyle(.secondary)
            Button("Schließen") { dismiss() }
        }.padding(50)
    }
}
