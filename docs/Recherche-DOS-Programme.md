# Recherche: Alte DOS-Programme als Bildschirmschoner-Motiv

Vorhaben V-1281 – Stand: 3. Dezember 2026

Gesucht waren alte DOS-Programme, deren Aussehen sich als Bildschirmschoner eignet.
MacDefrag hat heute eine feste Simulation (Kästchenkarte mit 80 × 35 Feldern, Lese-/Schreibkopf,
Fortschritt) mit fünf austauschbaren Optiken („Themen“) in `MacDefrag/MacDefragView.m`.
Je Programm ist deshalb vermerkt, ob es **auf diese Kästchenkarte passt** (also „nur“ ein
weiteres Thema wäre) oder **eine eigene Animation** bräuchte.

Entscheidung des Nutzers: Auch Motive außerhalb der Festplatten-Idee sind erwünscht, und
**echte Produktnamen dürfen auftauchen**. Weil MacDefrag öffentlich (MIT-Lizenz) und künftig
automatisch verteilt wird, steht bei jedem Programm eine grobe Einschätzung, wem Name und
Aussehen heute gehören. Das ist keine Rechtsberatung.

Legende für das Markenrisiko:

- **gering** – Name wird nicht mehr als Produkt geführt oder gehört einem Konzern, der solche
  Liebhaberprojekte erfahrungsgemäß duldet.
- **mittel** – Rechteinhaber existiert, die Marke ist aber nicht mehr das Hauptgeschäft.
- **hoch** – Name oder Produkt wird heute noch aktiv verkauft und beworben.

Grundsätzlich gilt für alle: Namen in Textform zeigen, **keine Original-Logos** (auch nicht das
Energy-Star-Logo) und keine Bildschirmfotos ins Projekt übernehmen. Alles wird wie bisher selbst
gezeichnet.

---

## Favoriten für den Nachbau

| # | Programm | Warum |
|---|---|---|
| ⭐ 1 | **ScanDisk (MS-DOS 6.2)** | Passt direkt auf die vorhandene Kästchenkarte, sehr bekanntes Bild, geringes Markenrisiko. Kleinster Aufwand. |
| ⭐ 2 | **MS-DOS 6.22 Setup** | Der blaue Einrichtungsbildschirm kennt fast jeder. Einfache Animation (Fortschrittsbalken + Dateinamen), geringes Markenrisiko. |
| ⭐ 3 | **PKZIP 2.04g** | Lebendige, ständig durchlaufende Textanzeige mit Prozentzählern – ganz anderes Motiv als Festplattenkästchen. Markenrisiko mittel (PKWARE verkauft PKZIP noch). Ausweichkandidat mit weniger Risiko: **F-PROT** (Marke eingestellt). |

Jeder Favorit kann ein eigenes Bau-Vorhaben werden.

---

## Gruppe A – als weiteres Thema auf der Kästchenkarte machbar

### 1. ScanDisk (MS-DOS 6.2 / 6.22) ⭐ Favorit

- **Aussehen:** Vollbild im Textmodus auf blauem Grund. Oben eine Liste der Prüfschritte
  („Media descriptor“, „File allocation tables“, „Directory structure“, „File system“,
  „Surface scan“), die nacheinander abgehakt werden. Bei der Oberflächenprüfung („Surface
  scan“) füllt sich eine Kästchenkarte der Festplatte Feld für Feld; geprüfte, unbenutzte und
  defekte Felder („B“) haben eigene Zeichen. Darunter Legende, Fortschritt in Prozent und eine
  Tastenleiste („Pause“, „More Info“, „Exit“).
- **Bild:** [Microsoft ScanDisk – Wikipedia](https://en.wikipedia.com/wiki/SCANDISK) (Bildschirmfoto der
  Textmodus-Fassung, wie sie auch in Windows 98 lief)
- **Passt auf Kästchenkarte:** Ja. Die Simulation muss nur „prüfen“ statt „verschieben“: Felder
  werden der Reihe nach gelesen und umgefärbt, ab und zu taucht ein defektes Feld auf. Die
  Prüfschritt-Liste oben wäre neu, ist aber nur Text.
- **Rechte:** Microsoft. Name „ScanDisk“ seit Windows XP nicht mehr genutzt, „MS-DOS“ ist eine
  Marke von Microsoft. Risiko **gering**.

### 2. Norton Speed Disk (Norton Utilities für DOS)

- **Aussehen:** Textmodus, blau/grau, große Karte aus Blockzeichen, rechts bzw. unten Legende
  („Used“, „Unused“, „Unmovable“, „Bad“) und Status mit Prozent. Microsoft hat Speed Disk für
  MS-DOS 6 als DEFRAG lizenziert – das vorhandene Thema „MS-DOS (DEFRAG)“ sieht ihm deshalb
  schon sehr ähnlich.
- **Bild:** [WinWorld – Norton Utilities 6.x, Bild „Speed Disk“](https://winworldpc.com/product/norton-utilities/6x),
  weitere Bilder bei [DOS Days – Norton Utilities 7](https://dosdays.co.uk/topics/letsexplore_nortonutils_7_pt3.php)
- **Passt auf Kästchenkarte:** Ja, praktisch eine Farbvariante des MS-DOS-Themas. Wenig Neues zu
  sehen, deshalb kein Favorit.
- **Rechte:** Marke „Norton“ gehört Gen Digital (früher Symantec) und wird für Virenschutz aktiv
  vermarktet. Risiko **hoch**.

### 3. PC Tools Compress (Central Point Software)

- **Aussehen:** Textmodus-Fenster im typischen PC-Tools-Stil mit Menüzeile, Karte der Festplatte
  aus Blockzeichen, Legende und Fortschrittsanzeige während des Optimierens.
- **Bild:** [WinWorld – PC Tools 6, Bild „Compress“](https://winworldpc.com/product/pc-tools/6x)
- **Passt auf Kästchenkarte:** Ja, als eigenes Thema mit anderen Farben und Rahmen.
- **Rechte:** Central Point wurde 1994 von Symantec gekauft (heute Gen Digital). Der Name
  „PC Tools“ wurde später von einer anderen Firma für Windows-Software genutzt, die Symantec 2008
  ebenfalls kaufte und 2013 einstellte. Risiko **mittel**.

### 4. SpinRite (Gibson Research)

- **Aussehen:** Textmodus mit großer „Graphic Status Display“: eine Karte der ganzen Partition aus
  Buchstaben und Zeichen, die den Zustand jedes Bereichs zeigen (ungeprüft gedimmt, geprüft,
  repariert, defekt). Dazu Statusfenster mit Zeiten und Prozent.
- **Bild:** [SpinRite-Bildschirmfotos – GRC](https://www.grc.com/srscreens.htm), ältere Fassung bei
  [WinWorld – SpinRite 1.2](https://winworldpc.com/product/spinrite)
- **Passt auf Kästchenkarte:** Teilweise. Die Karte selbst passt, aber Zeichen, Zustände und die
  Zusatzbildschirme sind eigen. Eher ein aufwendiges Thema.
- **Rechte:** GRC verkauft SpinRite heute noch (Version 6.1), das Aussehen ist also aktuelles
  Produktdesign. Risiko **hoch**.

---

## Gruppe B – braucht eine eigene Animation

### 5. MS-DOS 6.22 Setup ⭐ Favorit

- **Aussehen:** Blauer Vollbildschirm, oben weiß „Microsoft MS-DOS 6.22 Setup“ mit Doppellinie,
  in der Mitte ein Kasten mit Fortschrittsbalken („Setup is copying files…“ und Prozent),
  dazwischen Werbetafeln für die mitgelieferten Programme (Anti-Virus, Backup, DoubleSpace).
  Unten eine graue Statusleiste mit Tastenhinweisen und dem gerade kopierten Dateinamen.
  Zwischendurch die Aufforderung, die nächste Diskette einzulegen.
- **Bild:** [BetaWiki – MS-DOS 6.22 RTM, Abschnitt „Setup“](https://betawiki.net/wiki/MS-DOS_6.22_RTM)
  (Bildergalerie vom ersten bis zum letzten Setup-Schritt)
- **Passt auf Kästchenkarte:** Nein. Eigene, aber einfache Animation: Balken füllt sich,
  Dateinamen laufen durch, „Diskette 2 einlegen“, dann von vorn.
- **Rechte:** Microsoft, Marke „MS-DOS“. MS-DOS wird nicht mehr verkauft; Microsoft hat den
  Quellcode alter Versionen sogar offengelegt (das betrifft nicht die Marke). Risiko **gering**.

### 6. MSD – Microsoft Diagnostics

- **Aussehen:** Textmodus-Oberfläche mit vielen Knöpfen (Computer, Memory, Video, Network,
  OS Version, Mouse, Disk Drives, COM Ports, IRQ Status …), neben jedem eine Kurzangabe. Die
  Speicherübersicht zeigt eine Karte des oberen Speichers aus Zeichen.
- **Bild:** [Microsoft Diagnostics – Wikipedia](https://en.wikipedia.org/wiki/Microsoft_Diagnostics)
- **Passt auf Kästchenkarte:** Nein. Eigene Animation: Knöpfe werden „angeklickt“, Fenster mit
  Systemangaben gehen auf und zu. Die Speicherkarte könnte die Kästchen-Idee aufgreifen.
- **Rechte:** Microsoft, Programm seit Windows 95 eingestellt. Risiko **gering**.

### 7. Microsoft Anti-Virus (MSAV, MS-DOS 6)

- **Aussehen:** Textmodus-Fenster mit Knöpfen „Detect“, „Detect & Clean“, „Select new drive“,
  „Options“, „Exit“. Beim Prüfen läuft ein Balken, darüber der aktuelle Dateiname, am Ende eine
  Tabelle mit geprüften und befallenen Dateien.
- **Bild:** [Microsoft Anti-Virus – Wikipedia](https://en.wikipedia.org/wiki/Microsoft_Anti-Virus),
  Vorlage von Central Point bei [DOS Days – Central Point](https://www.dosdays.co.uk/topics/Software/centralpoint.php)
- **Passt auf Kästchenkarte:** Nein. Eigene Animation (durchlaufende Dateinamen, Balken,
  Ergebnistabelle).
- **Rechte:** Microsoft (lizenziert von Central Point), längst eingestellt. Risiko **gering**.

### 8. Speichertest beim Einschalten (Award BIOS)

- **Aussehen:** Schwarzer Bildschirm, oben links Hersteller und Version („Award Modular BIOS
  v4.51PG“), oben rechts das Energy-Star-Logo, darunter Prozessor und ein hochzählender
  Speichertest („Memory Test : 65536K OK“), dann die Erkennung der Laufwerke und unten „Press DEL
  to enter SETUP“. Danach eine Tabelle mit der erkannten Hardware.
- **Bild:** [Power-on self-test – Wikipedia](https://en.wikipedia.org/wiki/Power-on_self-test)
- **Passt auf Kästchenkarte:** Nein. Eigene, sehr einfache Textanimation – gut als Zwischenspiel
  vor einem Defrag-Durchlauf.
- **Rechte:** Award Software gehört seit 1998 zu Phoenix Technologies; der Name Award wird nicht
  mehr genutzt. Risiko **gering**. Das Energy-Star-Logo ist eine Marke der US-Umweltbehörde und
  sollte **nicht** nachgezeichnet werden.
- **Umgesetzt** (V-1309): als Startbildschirm vor dem ersten Durchlauf im DOS-, Windows-9x- und
  OS/2-Look – mit erfundenem BIOS-Namen und eigenem Emblem statt Award und Energy Star.

### 9. McAfee SCAN / VirusScan für DOS

- **Aussehen:** Schlichte Textausgabe: „Scanning memory for critical viruses…“, dann laufen
  Pfade und Dateinamen durch, am Ende eine Zusammenfassung mit Anzahl geprüfter Dateien. Spätere
  Fassungen hatten eine blaue Menü-Oberfläche.
- **Bild:** [DOS Days – McAfee](https://www.dosdays.co.uk/topics/Software/mcafee.php) (Bilder zu Version 3.0.4)
- **Passt auf Kästchenkarte:** Nein. Eigene Animation (durchlaufender Text).
- **Rechte:** Marke „McAfee“ gehört McAfee LLC und wird aktiv vermarktet. Risiko **hoch**.

### 10. F-PROT (FRISK Software)

- **Aussehen:** Textmodus mit Menü-Oberfläche, beim Prüfen ein Fenster mit durchlaufenden
  Dateinamen und Zählern für geprüfte und befallene Dateien.
- **Bild:** [DOS Days – FRISK Software](https://dosdays.co.uk/topics/Software/frisk.php)
  (Bilder „F-Prot v2.02 in action“ und Version 3.00)
- **Passt auf Kästchenkarte:** Nein. Eigene Animation, ähnlich wie MSAV.
- **Rechte:** FRISK wurde 2012 von Commtouch (später Cyren) übernommen, F-PROT wurde 2021
  eingestellt. Risiko **gering bis mittel**. Ausweich-Favorit für Platz 3.

### 11. PKZIP 2.04g (PKWARE) ⭐ Favorit

- **Aussehen:** Grauer Text auf Schwarz. Kopfzeile mit Programmname und Copyright, darunter je
  Datei eine Zeile wie „Deflating: COMMAND.COM (58%), done.“, wobei die Prozentzahl hochzählt.
  Schnell, rhythmisch, sehr typisch für die Zeit der Mailboxen.
- **Bild:** [PKZIP – Wikipedia](https://en.wikipedia.org/wiki/PKZIP) (Bildschirmfoto PKZIP 2.04g unter DOS)
- **Passt auf Kästchenkarte:** Nein. Eigene, einfache Textanimation; könnte sich mit PKUNZIP
  abwechseln („Inflating…“).
- **Rechte:** PKWARE verkauft PKZIP heute noch (für Firmen). Risiko **mittel**.

### 12. ARJ (Robert K. Jung)

- **Aussehen:** Ähnlich wie PKZIP: Textzeilen „Adding FILE.EXE“ mit hochlaufender Prozentzahl,
  dazu Kopfzeile mit Version und Seriennummer.
- **Bild:** [ARJ – Wikipedia](https://en.wikipedia.org/wiki/ARJ)
- **Passt auf Kästchenkarte:** Nein. Eigene Textanimation (fast gleiche Technik wie PKZIP, könnte
  als Variante mitlaufen).
- **Rechte:** ARJ Software (Robert Jung) besteht noch, das Produkt spielt aber kaum noch eine
  Rolle. Risiko **gering bis mittel**.

### 13. Norton Commander

- **Aussehen:** Zwei blaue Dateilisten nebeneinander mit cyanfarbener Schrift, oben eine
  Menüzeile, unten die Kommandozeile und die Leiste der Funktionstasten („1Help 2Menu 3View 4Edit
  5Copy 6RenMov 7Mkdir 8Delete 9PullDn 10Quit“). Beim Kopieren ein grauer Kasten mit
  Fortschrittsbalken.
- **Bild:** [Norton Commander – Wikipedia](https://en.wikipedia.org/wiki/Norton_Commander),
  [WinWorld – Norton Commander 3](https://winworldpc.com/product/norton-commander/3x)
- **Passt auf Kästchenkarte:** Nein. Eigene Animation: Auswahlbalken wandert, Ordner werden
  geöffnet, Dateien kopiert.
- **Rechte:** Norton Commander ist seit 1998 eingestellt, die Marke „Norton“ gehört aber Gen
  Digital und wird aktiv genutzt. Risiko **hoch** für den Namen; das Aussehen mit zwei blauen
  Listen ist dagegen Allgemeingut (viele Nachbauten wie Midnight Commander).

### 14. Memtest86+ (Zusatz, kein DOS-Programm im engen Sinn)

- **Aussehen:** Startet ohne Betriebssystem. Blauer bzw. schwarzer Bildschirm mit Kopfbereich
  (Prozessor, Cache, Speicher), Fortschritt je Test in Prozent, Liste der Testmuster, bei Fehlern
  eine rote Tabelle.
- **Bild:** [memtest.org](https://www.memtest.org/), [MemTest86 – Wikipedia](https://en.wikipedia.org/wiki/MemTest86)
- **Passt auf Kästchenkarte:** Nein. Eigene Textanimation.
- **Rechte:** Memtest86+ ist freie Software (GPL). Nicht verwechseln mit „MemTest86“ ohne Plus,
  das PassMark verkauft. Risiko **gering** (für Memtest86+).

---

## Übersicht

| # | Programm | Motiv | Kästchenkarte? | Markenrisiko | Favorit |
|---|---|---|---|---|---|
| 1 | ScanDisk | Festplatte prüfen | ja | gering | ⭐ |
| 2 | Norton Speed Disk | Defragmentieren | ja | hoch | |
| 3 | PC Tools Compress | Defragmentieren | ja | mittel | |
| 4 | SpinRite | Festplatte prüfen | teilweise | hoch | |
| 5 | MS-DOS 6.22 Setup | Einrichtung | nein | gering | ⭐ |
| 6 | MSD | Systeminfo | nein | gering | |
| 7 | Microsoft Anti-Virus | Virenscanner | nein | gering | |
| 8 | Award-BIOS-Speichertest | Startbildschirm | nein | gering | |
| 9 | McAfee SCAN | Virenscanner | nein | hoch | |
| 10 | F-PROT | Virenscanner | nein | gering–mittel | (Ersatz) |
| 11 | PKZIP | Packprogramm | nein | mittel | ⭐ |
| 12 | ARJ | Packprogramm | nein | gering–mittel | |
| 13 | Norton Commander | Dateimanager | nein | hoch | |
| 14 | Memtest86+ | Speichertest | nein | gering | |

## Grenzen dieser Recherche

- Die Programme wurden nicht selbst gestartet; die Beschreibungen stützen sich auf
  Bildschirmfotos und Texte aus den verlinkten Quellen und auf allgemeines Wissen. Vor dem Bau
  eines Themas lohnt ein genauer Blick auf die Bilder (Farben, Zeichen, Texte).
- Bildschirmfotos im Netz zeigen manchmal andere Versionen (z. B. ScanDisk aus Windows 98 statt
  MS-DOS 6.2). Die Quelle ist deshalb immer angegeben.
- Zum Sicherungsprogramm MSBACKUP (MS-DOS 6) wurde keine brauchbare Bildquelle gefunden.
- Die Einschätzung der Markenrechte ist grob und keine rechtliche Prüfung.

## Quellen

- [Microsoft ScanDisk – Wikipedia](https://en.wikipedia.com/wiki/SCANDISK)
- [SpinRite-Bildschirmfotos – GRC](https://www.grc.com/srscreens.htm)
- [WinWorld – SpinRite](https://winworldpc.com/product/spinrite)
- [WinWorld – Norton Utilities 6.x](https://winworldpc.com/product/norton-utilities/6x)
- [DOS Days – Norton Utilities 7, Teil 3](https://dosdays.co.uk/topics/letsexplore_nortonutils_7_pt3.php)
- [Norton Utilities – Wikipedia](https://en.wikipedia.org/wiki/Norton_Utilities)
- [WinWorld – PC Tools 6.x](https://winworldpc.com/product/pc-tools/6x)
- [PC Tools – Wikipedia](https://en.wikipedia.org/wiki/PC_Tools_(software))
- [DOS Days – Central Point Software](https://www.dosdays.co.uk/topics/Software/centralpoint.php)
- [BetaWiki – MS-DOS 6.22 RTM](https://betawiki.net/wiki/MS-DOS_6.22_RTM)
- [Microsoft Diagnostics – Wikipedia](https://en.wikipedia.org/wiki/Microsoft_Diagnostics)
- [Microsoft Anti-Virus – Wikipedia](https://en.wikipedia.org/wiki/Microsoft_Anti-Virus)
- [Power-on self-test – Wikipedia](https://en.wikipedia.org/wiki/Power-on_self-test)
- [DOS Days – McAfee](https://www.dosdays.co.uk/topics/Software/mcafee.php)
- [DOS Days – FRISK Software (F-PROT)](https://dosdays.co.uk/topics/Software/frisk.php)
- [PKZIP – Wikipedia](https://en.wikipedia.org/wiki/PKZIP)
- [ARJ – Wikipedia](https://en.wikipedia.org/wiki/ARJ)
- [Norton Commander – Wikipedia](https://en.wikipedia.org/wiki/Norton_Commander)
- [WinWorld – Norton Commander 3](https://winworldpc.com/product/norton-commander/3x)
- [memtest.org (Memtest86+)](https://www.memtest.org/)
- [MemTest86 – Wikipedia](https://en.wikipedia.org/wiki/MemTest86)
