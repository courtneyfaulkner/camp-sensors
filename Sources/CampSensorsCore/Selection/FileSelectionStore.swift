import Foundation

public struct FileSelectionStore: SelectionStore {
  public let fileURL: URL
  public var movesCorruptAside: Bool
  public var log: @Sendable (String) -> Void

  public static var defaultURL: URL {
    FileManager.default.homeDirectoryForCurrentUser
      .appendingPathComponent("Library/Application Support/CampSensors/settings.json")
  }

  public init(
    fileURL: URL = FileSelectionStore.defaultURL,
    movesCorruptAside: Bool,
    log: @escaping @Sendable (String) -> Void = { _ in }
  ) {
    self.fileURL = fileURL
    self.movesCorruptAside = movesCorruptAside
    self.log = log
  }

  public func load() -> MeterSettings {
    let manager = FileManager.default
    guard manager.fileExists(atPath: fileURL.path) else { return MeterSettings() }
    do {
      let data = try Data(contentsOf: fileURL)
      return try JSONDecoder().decode(MeterSettings.self, from: data)
    } catch {
      log("Could not read settings at \(fileURL.path): \(error)")
      if movesCorruptAside {
        moveCorruptAside(using: manager)
      }
      return MeterSettings()
    }
  }

  public func save(_ settings: MeterSettings) {
    do {
      let directory = fileURL.deletingLastPathComponent()
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      let encoder = JSONEncoder()
      encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
      try encoder.encode(settings).write(to: fileURL, options: .atomic)
    } catch {
      log("Could not save settings at \(fileURL.path): \(error)")
    }
  }

  private func moveCorruptAside(using manager: FileManager) {
    let backup = fileURL.deletingLastPathComponent().appendingPathComponent("settings.corrupt.json")
    do {
      if manager.fileExists(atPath: backup.path) {
        try manager.removeItem(at: backup)
      }
      try manager.moveItem(at: fileURL, to: backup)
    } catch {
      log("Could not move unreadable settings aside: \(error)")
    }
  }
}
