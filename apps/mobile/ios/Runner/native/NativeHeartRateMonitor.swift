import CoreBluetooth
import Foundation

/// Reicht die CoreBluetooth-Rückrufe an den Monitor weiter. Der Central läuft auf der
/// Main Queue (`queue: nil`), die Rückrufe sind deshalb auf dem Main Actor.
private final class HeartRateCentralBridge: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
  weak var owner: NativeHeartRateMonitor?

  /// Die Rückrufe kommen auf der Main Queue; der Monitor ist an den Main Actor gebunden.
  private func onMain(_ body: @MainActor (NativeHeartRateMonitor) -> Void) {
    MainActor.assumeIsolated {
      if let owner { body(owner) }
    }
  }

  func centralManagerDidUpdateState(_: CBCentralManager) {
    onMain { $0.centralStateChanged() }
  }

  func centralManager(
    _: CBCentralManager,
    didDiscover peripheral: CBPeripheral,
    advertisementData: [String: Any],
    rssi: NSNumber
  ) {
    let signal = rssi.intValue
    onMain { $0.didDiscover(peripheral, advertisementData: advertisementData, rssi: signal) }
  }

  func centralManager(_: CBCentralManager, didConnect peripheral: CBPeripheral) {
    onMain { $0.didConnect(peripheral) }
  }

  func centralManager(
    _: CBCentralManager,
    didFailToConnect peripheral: CBPeripheral,
    error _: Error?
  ) {
    onMain { $0.didFailToConnect(peripheral) }
  }

  func centralManager(
    _: CBCentralManager,
    didDisconnectPeripheral peripheral: CBPeripheral,
    error _: Error?
  ) {
    onMain { $0.didDisconnect(peripheral) }
  }

  func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
    let failed = error != nil
    onMain { $0.didDiscoverServices(peripheral, failed: failed) }
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didDiscoverCharacteristicsFor service: CBService,
    error: Error?
  ) {
    let failed = error != nil
    onMain { $0.didDiscoverCharacteristics(peripheral, service: service, failed: failed) }
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didUpdateValueFor characteristic: CBCharacteristic,
    error: Error?
  ) {
    let failed = error != nil
    onMain { $0.didUpdateValue(peripheral, characteristic: characteristic, failed: failed) }
  }
}

/// Pulsgurt über CoreBluetooth (Heart Rate Service 0x180D) mit nativem Puffer und
/// Zonenalarm (Design D3 und D4). Der Central entsteht erst bei der ersten Nutzung, damit
/// die Bluetooth-Berechtigung nicht beim Appstart abgefragt wird.
@MainActor
final class NativeHeartRateMonitor {
  static let heartRateService = CBUUID(string: "180D")
  static let heartRateMeasurement = CBUUID(string: "2A37")
  static let batteryService = CBUUID(string: "180F")
  static let batteryLevel = CBUUID(string: "2A19")
  nonisolated static let storedSensorKey = "com.gainer.mobile.cardio.sensorId"
  nonisolated static let tickIntervalSeconds: TimeInterval = 1
  nonisolated static let defaultSensorName = "Pulsgurt"
  /// Pseudo-Quelle der Apple Watch: kein Bluetooth, Werte kommen über WatchConnectivity.
  nonisolated static let watchSensorId = "apple-watch"
  nonisolated static let watchSensorName = "Apple Watch"
  /// So alt darf ein Watch-Wert beim Empfang höchstens sein. Mit ausgeschaltetem Display
  /// liefert die Uhr Werte verzögert oder gebündelt.
  nonisolated static let watchMaxDelaySeconds: TimeInterval = 60
  /// So lange nach dem letzten Empfang gilt die Uhr als verbunden.
  nonisolated static let watchConnectedSeconds: TimeInterval = 15

  private struct ScanEntry {
    var name: String
    var rssi: Int?
    var isConnected: Bool
  }

  private struct ActiveMonitoring {
    var config: PlatformCardioMonitoringConfig
    var alarm: CardioZoneAlarm
    var voiceSchedule: CardioVoiceSchedule
    var targetDuration: CardioTargetDuration
    var samples: [PlatformHeartRateSample] = []
    var sequence: Int64 = 0
  }

  private let defaults: UserDefaults
  private let alerts: NativeCardioAlerts
  private let liveActivity = NativeCardioLiveActivity()
  private let voice = NativeCardioVoice()
  var isSpeaking: Bool { voice.isSpeaking }
  private let bridge = HeartRateCentralBridge()

  private var central: CBCentralManager?
  private var peripheral: CBPeripheral?
  private var knownPeripherals: [UUID: CBPeripheral] = [:]
  private var scanResults: [UUID: ScanEntry] = [:]
  private var scanGeneration = 0

  /// Gemerkte Gurt-ID; nicht nil heißt, dass bei jedem Abbruch neu verbunden wird.
  private var targetSensorId: String?
  private var connectionState = "idle"
  private var hasConnected = false
  private var batteryPercent: Int?
  private var latestBpm: Int?
  private var latestAtMilliseconds: Int64?
  /// Empfangszeit des letzten angenommenen Watch-Werts; bestimmt den Verbindungszustand.
  private var lastWatchReceiveAt: Date?
  /// Jüngster Stand von Energie und Distanz der Uhr für die laufende iPhone-Einheit (#831).
  private var latestWatchMetrics: GainerWatchMetrics?

  private var monitoring: ActiveMonitoring?
  private var tickTimer: Timer?

  /// True, wenn die Apple Watch die gemerkte Quelle ist.
  var isWatchSource: Bool { targetSensorId == Self.watchSensorId }

  init(defaults: UserDefaults? = nil, alerts: NativeCardioAlerts? = nil) {
    // Im Initialisierer erzeugt, weil Standardargumente nicht auf dem Main Actor laufen.
    self.defaults = defaults ?? .standard
    self.alerts = alerts ?? NativeCardioAlerts()
    self.targetSensorId = self.defaults.string(forKey: Self.storedSensorKey)
    bridge.owner = self
  }

  // MARK: - Pigeon-Operationen

  /// Zustand und neue Messwerte. Legt den Central nur an, wenn ein Gurt gemerkt ist.
  func status(afterSequence: Int64) -> PlatformHeartRateStatus {
    if central == nil, targetSensorId != nil, !isWatchSource { ensureCentral() }
    let now = Date()
    evaluateAlarm(now: now)

    var samples: [PlatformHeartRateSample] = []
    if let monitoring {
      let start = min(Int(clamping: max(afterSequence, 0)), monitoring.samples.count)
      samples = Array(monitoring.samples[start...])
    }
    return PlatformHeartRateStatus(
      bluetoothState: bluetoothStateName,
      connectionState: isWatchSource ? watchConnectionState(now: now) : connectionState,
      lastSequence: monitoring?.sequence ?? 0,
      samples: samples,
      sensorId: targetSensorId,
      sensorName: sensorName,
      batteryPercent: batteryPercent.map { Int64($0) },
      latestBpm: latestBpm.map { Int64($0) },
      latestAtUtcEpochMilliseconds: latestAtMilliseconds,
      monitoringSessionId: monitoring?.config.sessionId,
      zoneState: monitoring?.alarm.zoneState.rawValue,
      liveActivityState: liveActivityStateName,
      watchActiveEnergyKcal: latestWatchMetrics?.activeEnergyKcal,
      watchDistanceMeters: latestWatchMetrics?.distanceMeters,
      watchMetricsSessionId: latestWatchMetrics?.sessionId,
      watchMetricsAtUtcEpochMilliseconds: latestWatchMetrics.map { Self.milliseconds($0.at) }
    )
  }

  func scan(durationMilliseconds: Int64) async throws -> [PlatformHeartRateSensor] {
    let manager = try await requirePoweredOn()
    let duration = min(max(durationMilliseconds, 500), 30_000)
    scanGeneration += 1
    let generation = scanGeneration
    scanResults.removeAll()

    for connected in manager.retrieveConnectedPeripherals(withServices: [Self.heartRateService]) {
      knownPeripherals[connected.identifier] = connected
      scanResults[connected.identifier] = ScanEntry(
        name: Self.displayName(connected.name), rssi: nil, isConnected: true)
    }
    if let peripheral, peripheral.state == .connected {
      scanResults[peripheral.identifier] = ScanEntry(
        name: Self.displayName(peripheral.name), rssi: nil, isConnected: true)
    }

    manager.scanForPeripherals(
      withServices: [Self.heartRateService],
      options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
    )
    try? await Task.sleep(nanoseconds: UInt64(duration) * 1_000_000)
    if scanGeneration == generation { manager.stopScan() }

    return scanResults
      .sorted { lhs, rhs in
        if lhs.value.isConnected != rhs.value.isConnected { return lhs.value.isConnected }
        let lhsRssi = lhs.value.rssi ?? Int.min
        let rhsRssi = rhs.value.rssi ?? Int.min
        if lhsRssi != rhsRssi { return lhsRssi > rhsRssi }
        return lhs.value.name < rhs.value.name
      }
      .map { id, entry in
        PlatformHeartRateSensor(
          id: id.uuidString,
          name: entry.name,
          isConnected: entry.isConnected,
          signalStrength: entry.rssi.map { Int64($0) }
        )
      }
  }

  /// Merkt den Gurt und beginnt zu verbinden; der Fortschritt steht in `status`.
  /// False, wenn das System den Gurt nicht kennt.
  func connect(sensorId: String) async throws -> Bool {
    if sensorId == Self.watchSensorId {
      selectWatch()
      return true
    }
    guard let uuid = UUID(uuidString: sensorId) else { return false }
    let manager = try await requirePoweredOn()
    guard let found = knownPeripherals[uuid] ?? manager.retrievePeripherals(withIdentifiers: [uuid]).first
    else { return false }
    knownPeripherals[uuid] = found
    if isWatchSource {
      // Wechsel von der Uhr zum Gurt: Watch-Werte gelten nicht für den Gurt.
      hasConnected = false
      latestBpm = nil
      latestAtMilliseconds = nil
      lastWatchReceiveAt = nil
    }
    targetSensorId = uuid.uuidString
    defaults.set(uuid.uuidString, forKey: Self.storedSensorKey)
    attach(found, manager: manager)
    return true
  }

  /// Trennt den Gurt und vergisst ihn; es folgt kein automatisches Neuverbinden.
  func disconnect() {
    targetSensorId = nil
    defaults.removeObject(forKey: Self.storedSensorKey)
    if let peripheral {
      central?.cancelPeripheralConnection(peripheral)
    }
    peripheral = nil
    connectionState = "idle"
    hasConnected = false
    batteryPercent = nil
    latestBpm = nil
    latestAtMilliseconds = nil
    lastWatchReceiveAt = nil
  }

  /// Startet Puffer und Alarm und ersetzt eine laufende Überwachung.
  func startMonitoring(_ config: PlatformCardioMonitoringConfig) async {
    let previousUsedLiveActivity = monitoring?.config.liveActivityEnabled ?? false
    let now = Date()
    monitoring = ActiveMonitoring(
      config: config,
      alarm: CardioZoneAlarm(config: Self.alarmConfig(from: config), now: now),
      voiceSchedule: Self.voiceSchedule(from: config, now: now),
      targetDuration: CardioTargetDuration(
        targetSeconds: config.targetDurationSeconds.map { Int(clamping: $0) },
        activeSeconds: Self.alarmConfig(from: config).activeSeconds(now: now))
    )
    if config.voiceEnabled != true { voice.stop() }
    startTimer()
    if central == nil {
      if targetSensorId != nil, !isWatchSource { ensureCentral() }
    } else {
      reconnectStoredSensor()
    }
    await planTarget(config, now: now)

    if config.liveActivityEnabled {
      await liveActivity.start(
        sessionId: config.sessionId,
        title: config.title,
        startedAt: Date(timeIntervalSince1970: Double(config.startedAtUtcEpochMilliseconds) / 1000),
        state: liveActivityState(now: now)
      )
    } else if previousUsedLiveActivity {
      await liveActivity.end()
    }
  }

  /// Ändert Zone und Optionen, ohne Puffer und Sequenzen zurückzusetzen.
  func updateMonitoring(_ config: PlatformCardioMonitoringConfig) async {
    guard let current = monitoring, current.config.sessionId == config.sessionId else { return }
    let now = Date()
    monitoring?.config = config
    if current.config.voiceIntervalMinutes != config.voiceIntervalMinutes {
      monitoring?.voiceSchedule = Self.voiceSchedule(from: config, now: now)
    }
    if config.voiceEnabled != true { voice.stop() }
    let events = monitoring?.alarm.update(config: Self.alarmConfig(from: config), now: now) ?? []
    if config.voiceEnabled == true,
      let text = Self.pauseAnnouncement(from: current.config, to: config)
    {
      voice.speak(text)
    }
    handle(events)
    await planTarget(config, now: now)

    if config.liveActivityEnabled {
      // Fehlt die Activity (beim Start aus oder vom System beendet), erneut starten.
      // Hat der Nutzer sie weggewischt, bleibt sie für diese Session weg.
      let activityState = liveActivity.state(sessionId: config.sessionId)
      if current.config.liveActivityEnabled, activityState == "running" {
        await liveActivity.update(state: liveActivityState(now: now))
      } else if !current.config.liveActivityEnabled || activityState != "dismissed" {
        await liveActivity.start(
          sessionId: config.sessionId,
          title: config.title,
          startedAt: Date(timeIntervalSince1970: Double(config.startedAtUtcEpochMilliseconds) / 1000),
          state: liveActivityState(now: now)
        )
      }
    } else if current.config.liveActivityEnabled {
      await liveActivity.end()
    }
  }

  /// Spricht eine Ansage aus Dart, etwa die Kilometeransage (#823), mit derselben Stimme wie die
  /// Zonen- und Intervallansagen, damit sie sich nicht überlagern.
  func speakAnnouncement(_ text: String) {
    voice.speak(text)
  }

  /// Beendet die Überwachung der Session; andere Session-IDs werden ignoriert.
  func stopMonitoring(sessionId: String) async {
    guard let current = monitoring, current.config.sessionId == sessionId else { return }
    monitoring = nil
    tickTimer?.invalidate()
    tickTimer = nil
    voice.stop()
    await alerts.scheduleTarget(nil, at: nil, soundId: current.config.soundId)
    await liveActivity.end()
    await alerts.clearDelivered()
  }

  /// Beendet Activities und die geplante Meldung zur Zieldauer, die ein früherer Prozess
  /// hinterlassen hat. Die Überwachung ist nach einem Neustart weg; Dart startet sie bei
  /// Bedarf neu und plant die Meldung dabei wieder.
  func endOrphanedLiveActivities() async {
    guard monitoring == nil else { return }
    await alerts.scheduleTarget(nil, at: nil, soundId: "")
    guard monitoring == nil else { return }
    await liveActivity.end()
  }

  /// Zustand der Live Activity der laufenden Überwachung; nil ohne Überwachung oder wenn
  /// sie keine Live Activity nutzt (Erholung, HRV).
  private var liveActivityStateName: String? {
    guard let config = monitoring?.config, config.liveActivityEnabled else { return nil }
    return liveActivity.state(sessionId: config.sessionId)
  }

  // MARK: - Apple Watch

  /// Pulswert der Uhr; läuft durch dieselbe Verarbeitung wie ein Gurtwert, ohne RR.
  /// Verworfen, wenn die Uhr nicht die gemerkte Quelle ist oder der Wert älter als
  /// `watchMaxDelaySeconds` ist.
  func receiveWatchHeartRate(bpm: Int, at time: Date, now: Date = Date()) {
    guard isWatchSource, (25...250).contains(bpm) else { return }
    // Uhrzeiten von Uhr und iPhone weichen leicht ab: nie in der Zukunft, nie rückwärts.
    let at = min(time, now)
    guard now.timeIntervalSince(at) <= Self.watchMaxDelaySeconds else { return }
    if let latestAtMilliseconds, Self.milliseconds(at) <= latestAtMilliseconds { return }
    hasConnected = true
    lastWatchReceiveAt = now
    handle(HeartRateMeasurement(bpm: bpm, rrIntervalsMs: []), at: at, receivedAt: now)
  }

  /// Stand von Energie und Distanz der Uhr (#831), unabhängig von der Pulsquelle. Hält je
  /// Einheit den jüngsten Stand; ein älterer Stand derselben Einheit wird verworfen, eine andere
  /// Einheit ersetzt ihn. Summen sind kumulativ, deshalb gibt es keine Altersgrenze wie beim Puls.
  func receiveWatchMetrics(_ metrics: GainerWatchMetrics, now: Date = Date()) {
    // Uhrzeiten von Uhr und iPhone weichen leicht ab: nie in der Zukunft.
    let at = min(metrics.at, now)
    if let latest = latestWatchMetrics, latest.sessionId == metrics.sessionId, at <= latest.at {
      return
    }
    latestWatchMetrics = GainerWatchMetrics(
      sessionId: metrics.sessionId,
      activeEnergyKcal: metrics.activeEnergyKcal,
      distanceMeters: metrics.distanceMeters,
      at: at)
  }

  /// `connected`, solange der letzte Watch-Wert vor höchstens `watchConnectedSeconds`
  /// empfangen wurde; mit Überwachung sonst `connecting` (noch kein Wert) oder
  /// `reconnecting`, ohne Überwachung `idle`.
  func watchConnectionState(now: Date) -> String {
    if let lastWatchReceiveAt, now.timeIntervalSince(lastWatchReceiveAt) <= Self.watchConnectedSeconds {
      return "connected"
    }
    guard monitoring != nil else { return "idle" }
    return hasConnected ? "reconnecting" : "connecting"
  }

  private var sensorName: String? {
    guard let targetSensorId else { return nil }
    if targetSensorId == Self.watchSensorId { return Self.watchSensorName }
    return peripheral?.name ?? Self.defaultSensorName
  }

  /// Merkt die Uhr als Quelle; ein verbundener Gurt wird getrennt.
  private func selectWatch() {
    if let peripheral {
      central?.cancelPeripheralConnection(peripheral)
    }
    peripheral = nil
    hasConnected = false
    batteryPercent = nil
    latestBpm = nil
    latestAtMilliseconds = nil
    lastWatchReceiveAt = nil
    connectionState = "idle"
    targetSensorId = Self.watchSensorId
    defaults.set(Self.watchSensorId, forKey: Self.storedSensorKey)
  }

  // MARK: - Central

  private var bluetoothStateName: String {
    guard let central else { return "unknown" }
    switch central.state {
    case .poweredOn: return "poweredOn"
    case .poweredOff: return "poweredOff"
    case .unauthorized: return "unauthorized"
    case .unsupported: return "unsupported"
    case .resetting: return "resetting"
    case .unknown: return "unknown"
    @unknown default: return "unknown"
    }
  }

  @discardableResult
  private func ensureCentral() -> CBCentralManager {
    if let central { return central }
    // Keine System-Warnung bei ausgeschaltetem Bluetooth; die App erklärt es selbst.
    let manager = CBCentralManager(
      delegate: bridge,
      queue: nil,
      options: [CBCentralManagerOptionShowPowerAlertKey: false]
    )
    central = manager
    return manager
  }

  /// Wartet kurz auf einen bekannten Zustand und wirft, wenn Bluetooth nicht bereit ist.
  private func requirePoweredOn() async throws -> CBCentralManager {
    let manager = ensureCentral()
    let deadline = Date().addingTimeInterval(3)
    while (manager.state == .unknown || manager.state == .resetting), Date() < deadline {
      try? await Task.sleep(nanoseconds: 100_000_000)
    }
    switch manager.state {
    case .poweredOn:
      return manager
    case .unauthorized:
      throw PigeonError(
        code: "bluetooth_unauthorized", message: "Bluetooth access is not allowed for Gainer.", details: nil)
    case .unsupported:
      throw PigeonError(
        code: "bluetooth_unsupported", message: "Bluetooth Low Energy is not supported on this device.",
        details: nil)
    default:
      throw PigeonError(
        code: "bluetooth_powered_off", message: "Bluetooth is turned off or not ready.", details: nil)
    }
  }

  private static func displayName(_ name: String?) -> String {
    guard let name = name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else {
      return defaultSensorName
    }
    return name
  }

  /// Verbindet den Gurt; ein anderer, noch verbundener Gurt wird zuvor getrennt.
  private func attach(_ target: CBPeripheral, manager: CBCentralManager) {
    if let current = peripheral, current.identifier != target.identifier {
      manager.cancelPeripheralConnection(current)
      hasConnected = false
      batteryPercent = nil
    }
    peripheral = target
    target.delegate = bridge
    switch target.state {
    case .connected:
      connectionState = "connected"
      hasConnected = true
      target.discoverServices([Self.heartRateService, Self.batteryService])
    case .connecting:
      connectionState = hasConnected ? "reconnecting" : "connecting"
    default:
      connectionState = hasConnected ? "reconnecting" : "connecting"
      manager.connect(target, options: nil)
    }
  }

  /// Verbindet den gemerkten Gurt nach dem Start oder nach einem Bluetooth-Neustart.
  private func reconnectStoredSensor() {
    guard !isWatchSource, let central, central.state == .poweredOn, let id = targetSensorId,
      let uuid = UUID(uuidString: id)
    else { return }
    if let current = peripheral, current.identifier == uuid,
      current.state == .connected || current.state == .connecting
    {
      return
    }
    guard let found = knownPeripherals[uuid] ?? central.retrievePeripherals(withIdentifiers: [uuid]).first
    else { return }
    knownPeripherals[uuid] = found
    attach(found, manager: central)
  }

  // MARK: - Rückrufe der Bridge

  fileprivate func centralStateChanged() {
    guard let central, !isWatchSource else { return }
    if central.state == .poweredOn {
      reconnectStoredSensor()
    } else {
      connectionState = targetSensorId == nil ? "idle" : "reconnecting"
    }
  }

  fileprivate func didDiscover(_ discovered: CBPeripheral, advertisementData: [String: Any], rssi: Int) {
    knownPeripherals[discovered.identifier] = discovered
    let advertisedName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
    // 127 heißt „nicht verfügbar“.
    let signal: Int? = rssi == 127 ? nil : rssi
    scanResults[discovered.identifier] = ScanEntry(
      name: Self.displayName(discovered.name ?? advertisedName),
      rssi: signal,
      isConnected: scanResults[discovered.identifier]?.isConnected ?? false
    )
  }

  fileprivate func didConnect(_ connected: CBPeripheral) {
    guard connected.identifier == peripheral?.identifier else { return }
    hasConnected = true
    connectionState = "connected"
    connected.discoverServices([Self.heartRateService, Self.batteryService])
  }

  fileprivate func didFailToConnect(_ failed: CBPeripheral) {
    guard failed.identifier == peripheral?.identifier, targetSensorId != nil else { return }
    connectionState = hasConnected ? "reconnecting" : "connecting"
    // Kurze Pause, damit ein dauerhaft fehlschlagender Versuch keine enge Schleife bildet.
    Task { [weak self] in
      try? await Task.sleep(nanoseconds: 2_000_000_000)
      guard let self, let central = self.central, central.state == .poweredOn,
        self.targetSensorId != nil, self.peripheral?.identifier == failed.identifier
      else { return }
      central.connect(failed, options: nil)
    }
  }

  fileprivate func didDisconnect(_ disconnected: CBPeripheral) {
    guard disconnected.identifier == peripheral?.identifier, targetSensorId != nil else { return }
    // Nicht vom Nutzer getrennt: sofort wieder verbinden, ohne Timeout. iOS stellt die
    // Verbindung her, sobald der Gurt wieder sendet.
    connectionState = "reconnecting"
    central?.connect(disconnected, options: nil)
  }

  fileprivate func didDiscoverServices(_ discovered: CBPeripheral, failed: Bool) {
    guard !failed, discovered.identifier == peripheral?.identifier else { return }
    for service in discovered.services ?? [] {
      if service.uuid == Self.heartRateService {
        discovered.discoverCharacteristics([Self.heartRateMeasurement], for: service)
      } else if service.uuid == Self.batteryService {
        discovered.discoverCharacteristics([Self.batteryLevel], for: service)
      }
    }
  }

  fileprivate func didDiscoverCharacteristics(_ discovered: CBPeripheral, service: CBService, failed: Bool) {
    guard !failed, discovered.identifier == peripheral?.identifier else { return }
    for characteristic in service.characteristics ?? [] {
      if characteristic.uuid == Self.heartRateMeasurement {
        discovered.setNotifyValue(true, for: characteristic)
      } else if characteristic.uuid == Self.batteryLevel {
        discovered.readValue(for: characteristic)
        discovered.setNotifyValue(true, for: characteristic)
      }
    }
  }

  fileprivate func didUpdateValue(_ source: CBPeripheral, characteristic: CBCharacteristic, failed: Bool) {
    guard !failed, source.identifier == peripheral?.identifier, let data = characteristic.value else { return }
    let bytes = [UInt8](data)
    if characteristic.uuid == Self.heartRateMeasurement,
       let measurement = HeartRateMeasurementParser.parse(bytes) {
      handle(measurement, at: Date())
    } else if characteristic.uuid == Self.batteryLevel,
              let level = HeartRateMeasurementParser.parseBattery(bytes) {
      batteryPercent = level
    }
  }

  // MARK: - Messwerte und Alarm

  /// `receivedAt` ist die Empfangszeit eines verspäteten Watch-Werts: Alarm und Live Activity
  /// laufen auf ihr, damit ein verspäteter Wert weder „Signal verloren“ noch eine frühere
  /// Phase auslöst. Die Probe behält ihre Messzeit.
  private func handle(_ measurement: HeartRateMeasurement, at time: Date, receivedAt: Date? = nil) {
    // 0 bpm meldet der Gurt ohne Hautkontakt; das zählt als „kein Signal“.
    guard measurement.bpm > 0 else { return }
    let milliseconds = Self.milliseconds(time)
    latestBpm = measurement.bpm
    latestAtMilliseconds = milliseconds
    guard monitoring != nil else { return }

    monitoring?.sequence += 1
    if let sequence = monitoring?.sequence {
      monitoring?.samples.append(
        PlatformHeartRateSample(
          sequence: sequence,
          atUtcEpochMilliseconds: milliseconds,
          bpm: Int64(measurement.bpm),
          rrIntervalsMs: measurement.rrIntervalsMs.map { Int64($0) }
        ))
    }
    let alarmTime = receivedAt ?? time
    let events = monitoring?.alarm.record(bpm: measurement.bpm, at: alarmTime) ?? []
    handle(events)
    pushLiveActivity(now: alarmTime)
  }

  /// Zeit für Signalverlust und Wiederholungen, unabhängig von neuen Messwerten.
  private func evaluateAlarm(now: Date) {
    guard monitoring != nil else { return }
    let events = monitoring?.alarm.tick(now: now) ?? []
    handle(events)
  }

  private func tick() {
    guard monitoring != nil else { return }
    let now = Date()
    evaluateAlarm(now: now)
    announceInterval(now: now)
    announceTarget(now: now)
    pushLiveActivity(now: now)
  }

  /// Sagt im gewählten Intervall aktiver Zeit Dauer und Puls an; in einer Pause steht
  /// die aktive Zeit still.
  private func announceInterval(now: Date) {
    guard let config = monitoring?.config, config.voiceEnabled == true,
      config.pausedAtUtcEpochMilliseconds == nil,
      let minutes = monitoring?.voiceSchedule.due(
        activeSeconds: Self.alarmConfig(from: config).activeSeconds(now: now))
    else { return }
    // Ein veralteter Puls (Signalverlust) wird nicht vorgelesen. Bei der Uhr zählt wie im
    // Zonenalarm die Empfangszeit, weil ihre Werte verspätet ankommen dürfen.
    var bpm = latestBpm
    let lastAt: Date? =
      isWatchSource
      ? lastWatchReceiveAt
      : latestAtMilliseconds.map { Date(timeIntervalSince1970: TimeInterval($0) / 1000) }
    if let lastAt, now.timeIntervalSince(lastAt) > CardioZoneAlarm.signalTimeoutSeconds {
      bpm = nil
    }
    voice.speak(CardioVoiceText.intervalText(minutes: minutes, bpm: bpm))
  }

  /// Sagt die erreichte Zieldauer einmal an; die Mitteilung dazu ist schon geplant.
  private func announceTarget(now: Date) {
    guard let config = monitoring?.config,
      monitoring?.targetDuration.due(
        activeSeconds: Self.alarmConfig(from: config).activeSeconds(now: now)) == true,
      config.voiceEnabled == true
    else { return }
    voice.speak(CardioVoiceText.targetReached)
  }

  /// Plant die Mitteilung zur Zieldauer neu: nach Start, Fortsetzen und jeder Änderung; in
  /// der Pause, in der Erholung und nach dem Erreichen entfällt sie.
  private func planTarget(_ config: PlatformCardioMonitoringConfig, now: Date) async {
    let target = config.targetDurationSeconds.map { Int(clamping: $0) }
    await alerts.scheduleTarget(
      target.map { CardioAlertMessage.targetReached(targetSeconds: $0, title: config.title) },
      at: CardioTargetDuration.fireDate(
        targetSeconds: target, config: Self.alarmConfig(from: config), now: now),
      soundId: config.soundId)
  }

  private func handle(_ events: [CardioZoneEvent]) {
    guard let config = monitoring?.config, !events.isEmpty else { return }
    // Zonenmeldungen nennen die Zone, die gerade gilt (ggf. die der Phase).
    let zone = monitoring?.alarm.activeZone
    let speaks = config.voiceEnabled == true
    for event in events {
      if speaks { voice.speak(CardioVoiceText.text(for: event)) }
      let alerts = alerts
      let soundId = config.soundId
      Task {
        // Mit Sprachansage bleibt die Meldung stumm, damit nichts doppelt klingt.
        await alerts.post(
          event: event,
          zoneLowBpm: zone?.lowerBound,
          zoneHighBpm: zone?.upperBound,
          soundId: soundId,
          silent: speaks
        )
      }
    }
  }

  private func startTimer() {
    tickTimer?.invalidate()
    let timer = Timer(timeInterval: Self.tickIntervalSeconds, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated {
        if let self { self.tick() }
      }
    }
    RunLoop.main.add(timer, forMode: .common)
    tickTimer = timer
  }

  // MARK: - Live Activity

  private func liveActivityState(now: Date) -> GainerCardioActivityAttributes.ContentState {
    let zoneState = monitoring?.alarm.zoneState ?? .none
    // Ohne Signal zeigt die Activity keinen veralteten Puls.
    let bpm = zoneState == .noSignal ? nil : latestBpm
    let zone = monitoring?.alarm.activeZone
    let phase = monitoring?.alarm.currentPhase
    let phaseIndex = monitoring?.alarm.currentPhaseIndex
    let alarmConfig = monitoring.map { Self.alarmConfig(from: $0.config) }
    let active = alarmConfig?.activeSeconds(now: now)
    // Laufend zählt das System ab Start + Pausensumme; pausiert steht die aktive Zeit.
    let timerStart = alarmConfig.map { $0.startedAt.addingTimeInterval(TimeInterval($0.pausedSeconds)) }
    let isPaused = alarmConfig?.isPaused == true
    let phaseRemaining = phase.flatMap { phase in
      active.map { max(0, Int((TimeInterval(phase.endOffsetSeconds) - $0).rounded(.up))) }
    }
    return GainerCardioActivityAttributes.ContentState(
      bpm: bpm,
      zoneLowBpm: zone?.lowerBound,
      zoneHighBpm: zone?.upperBound,
      zoneState: zoneState.rawValue,
      updatedAt: now,
      phaseName: phase?.name,
      phaseIndex: phaseIndex.map { $0 + 1 },
      phaseCount: phase == nil ? nil : monitoring?.config.phases?.count,
      phaseEndsAt: isPaused
        ? nil
        : phase.flatMap { phase in
          timerStart?.addingTimeInterval(TimeInterval(phase.endOffsetSeconds))
        },
      timerStart: timerStart,
      pausedElapsedSeconds: isPaused ? active.map { Int($0) } : nil,
      pausedPhaseRemainingSeconds: isPaused ? phaseRemaining : nil
    )
  }

  private func pushLiveActivity(now: Date) {
    guard monitoring?.config.liveActivityEnabled == true else { return }
    let state = liveActivityState(now: now)
    Task { await liveActivity.update(state: state) }
  }

  // MARK: - Hilfen

  nonisolated static func alarmConfig(from config: PlatformCardioMonitoringConfig) -> CardioZoneAlarmConfig {
    CardioZoneAlarmConfig(
      zoneLowBpm: config.zoneLowBpm.map { Int(clamping: $0) },
      zoneHighBpm: config.zoneHighBpm.map { Int(clamping: $0) },
      graceSeconds: Int(clamping: config.graceSeconds),
      repeatSeconds: Int(clamping: config.repeatSeconds),
      warmupSeconds: Int(clamping: config.warmupSeconds),
      startedAt: Date(timeIntervalSince1970: Double(config.startedAtUtcEpochMilliseconds) / 1000),
      alertsEnabled: config.alertsEnabled,
      phases: (config.phases ?? []).map {
        CardioPhase(
          startOffsetSeconds: Int(clamping: $0.startOffsetSeconds),
          durationSeconds: Int(clamping: $0.durationSeconds),
          name: $0.name,
          zoneLowBpm: $0.zoneLowBpm.map { Int(clamping: $0) },
          zoneHighBpm: $0.zoneHighBpm.map { Int(clamping: $0) }
        )
      },
      pausedSeconds: Int(clamping: max(config.pausedSeconds ?? 0, 0)),
      pausedAt: config.pausedAtUtcEpochMilliseconds.map { Date(timeIntervalSince1970: Double($0) / 1000) }
    )
  }

  /// „Pausiert.“ beim Wechsel in die Pause, „Weiter.“ beim Fortsetzen; sonst nil.
  nonisolated static func pauseAnnouncement(
    from previous: PlatformCardioMonitoringConfig, to next: PlatformCardioMonitoringConfig
  ) -> String? {
    switch (previous.pausedAtUtcEpochMilliseconds == nil, next.pausedAtUtcEpochMilliseconds == nil) {
    case (true, false): return CardioVoiceText.paused
    case (false, true): return CardioVoiceText.resumed
    default: return nil
    }
  }

  nonisolated static func voiceSchedule(from config: PlatformCardioMonitoringConfig, now: Date) -> CardioVoiceSchedule {
    CardioVoiceSchedule(
      intervalMinutes: config.voiceIntervalMinutes.map { Int(clamping: $0) },
      activeSeconds: alarmConfig(from: config).activeSeconds(now: now)
    )
  }

  private static func milliseconds(_ date: Date) -> Int64 {
    Int64((date.timeIntervalSince1970 * 1000).rounded())
  }
}
