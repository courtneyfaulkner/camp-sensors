import AppKit
import SwiftUI

struct PanelSizeKey: PreferenceKey {
  static let defaultValue: CGSize = .zero

  static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
    let next = nextValue()
    if next != .zero { value = next }
  }
}

/// Sizes the menu-bar panel to the SwiftUI content. The system window otherwise
/// keeps a previous, taller size and leaves the short list floating inside it.
struct PanelWindowFitter: NSViewRepresentable {
  var size: CGSize

  func makeCoordinator() -> Coordinator {
    Coordinator()
  }

  func makeNSView(context: Context) -> NSView {
    let view = NSView()
    context.coordinator.view = view
    return view
  }

  func updateNSView(_ view: NSView, context: Context) {
    context.coordinator.view = view
    context.coordinator.size = size
    context.coordinator.schedule()
  }

  @MainActor
  final class Coordinator {
    weak var view: NSView?
    var size: CGSize = .zero

    func schedule() {
      apply(attempt: 0)
    }

    private func apply(attempt: Int) {
      guard size.width > 1, size.height > 1, let view else { return }
      guard let window = view.window else {
        guard attempt < 6 else { return }
        Task { @MainActor in
          self.apply(attempt: attempt + 1)
        }
        return
      }
      let content = window.contentRect(forFrameRect: window.frame)
      guard abs(content.width - size.width) > 0.5 || abs(content.height - size.height) > 0.5
      else { return }
      var next = content
      next.size = size
      next.origin.x = content.midX - size.width / 2
      next.origin.y = content.maxY - size.height
      window.setFrame(window.frameRect(forContentRect: next), display: true)
    }
  }
}
