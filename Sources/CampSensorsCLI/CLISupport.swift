import CampSensorsCore
import Darwin
import Foundation

final class EventInbox: @unchecked Sendable {
  private let lock = NSLock()
  private var events: [ScannerEvent] = []

  func add(_ event: ScannerEvent) {
    lock.lock()
    events.append(event)
    lock.unlock()
  }

  func drain() -> [ScannerEvent] {
    lock.lock()
    defer { lock.unlock() }
    let copy = events
    events = []
    return copy
  }
}

final class InterruptFlag: @unchecked Sendable {
  private let lock = NSLock()
  private var tripped = false

  var isTripped: Bool {
    lock.lock()
    defer { lock.unlock() }
    return tripped
  }

  func trip() {
    lock.lock()
    tripped = true
    lock.unlock()
  }

  static func install(_ flag: InterruptFlag) -> DispatchSourceSignal {
    signal(SIGINT, SIG_IGN)
    let source = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
    source.setEventHandler { flag.trip() }
    source.resume()
    return source
  }
}

func launchingAppName() -> String {
  var pid = getppid()
  for _ in 0..<10 {
    if let name = appName(containing: pid) {
      return name
    }
    let parent = parentPID(pid)
    if parent <= 1 || parent == pid { break }
    pid = parent
  }
  return "Terminal"
}

private func appName(containing pid: Int32) -> String? {
  var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
  let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
  guard length > 0 else { return nil }
  let bytes = buffer.prefix(Int(length)).map { UInt8(bitPattern: $0) }
  var url = URL(fileURLWithPath: String(decoding: bytes, as: UTF8.self))
  while url.path != "/" {
    if url.pathExtension == "app" {
      return url.deletingPathExtension().lastPathComponent
    }
    url.deleteLastPathComponent()
  }
  return nil
}

private func parentPID(_ pid: Int32) -> Int32 {
  var info = proc_bsdinfo()
  let size = Int32(MemoryLayout<proc_bsdinfo>.stride)
  let result = proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size)
  guard result == size else { return 0 }
  return Int32(info.pbi_ppid)
}
