import SwiftUI

/// A menu-bar item: full-width text that takes the system highlight on hover.
struct MenuCommand: View {
  var title: String
  var checked = false
  var compact = false
  var shortcut: KeyEquivalent? = nil
  var action: () -> Void

  @State private var hovering = false

  private var filled: Bool {
    hovering || (checked && compact)
  }

  var body: some View {
    Button(action: action) {
      HStack(spacing: 8) {
        Text(title)
        if !compact {
          Spacer(minLength: 12)
          if checked {
            Image(systemName: "checkmark")
          }
        }
      }
      .font(.system(size: 13))
      .padding(.horizontal, compact ? 4 : 10)
      .frame(maxWidth: .infinity, minHeight: 22, alignment: compact ? .center : .leading)
      .contentShape(Rectangle())
      .foregroundStyle(filled ? Color(nsColor: .selectedMenuItemTextColor) : Color.primary)
      .background {
        if filled {
          RoundedRectangle(cornerRadius: 4)
            .fill(Color(nsColor: .selectedContentBackgroundColor))
        }
      }
    }
    .buttonStyle(.plain)
    .modifier(MenuShortcut(key: shortcut))
    .onHover { hovering = $0 }
    .padding(.horizontal, compact ? 0 : 5)
  }
}

private struct MenuShortcut: ViewModifier {
  var key: KeyEquivalent?

  @ViewBuilder func body(content: Content) -> some View {
    if let key {
      content.keyboardShortcut(key)
    } else {
      content
    }
  }
}

struct MenuInfo: View {
  var text: String
  var prominent = false

  var body: some View {
    Text(text)
      .font(.system(size: 13))
      .foregroundStyle(prominent ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
      .padding(.horizontal, 15)
      .frame(maxWidth: .infinity, minHeight: prominent ? 22 : 18, alignment: .leading)
  }
}
