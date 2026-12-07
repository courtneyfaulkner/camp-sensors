import AppKit
import CampSensorsCore
import SwiftUI

struct PanelView: View {
  var model: AppModel
  @State private var panelSize: CGSize = .zero

  var body: some View {
    let glance = model.glance
    let hasMeters = !glance.rows.isEmpty
    let hasSpread = glance.spread != nil
    let hasOthers = !glance.others.isEmpty
    let hasMessage = glance.availabilityMessage != nil

    VStack(alignment: .leading, spacing: 0) {
      if let message = glance.availabilityMessage {
        MenuInfo(text: message)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.vertical, 4)
      }

      if hasMeters {
        if hasMessage { menuDivider }
        ForEach(Array(glance.rows.enumerated()), id: \.element.id) { index, row in
          if index > 0 { menuDivider }
          meterSection(row)
        }
      }

      if let spread = glance.spread {
        if hasMessage || hasMeters { menuDivider }
        MenuInfo(
          text:
            "\(PlaceRole.inside.title) − \(PlaceRole.outside.title) \(spread.text)\(spread.isStale ? ", stale" : "")",
          prominent: true
        )
      }

      if hasOthers {
        if hasMessage || hasMeters || hasSpread { menuDivider }
        MenuInfo(text: "Nearby")
        ForEach(glance.others) { other in
          MenuCommand(title: "\(other.shortID)  \(other.temperature)") {
            model.registry.select(other.id)
          }
        }
      }

      if hasMessage || hasMeters || hasSpread || hasOthers { menuDivider }
      MenuCommand(title: "Quit", shortcut: "q") { NSApplication.shared.terminate(nil) }
    }
    .padding(.vertical, 5)
    .frame(width: 280)
    .fixedSize()
    .background {
      GeometryReader { geo in
        Color.clear.preference(key: PanelSizeKey.self, value: geo.size)
      }
    }
    .onPreferenceChange(PanelSizeKey.self) { panelSize = $0 }
    .background(PanelWindowFitter(size: panelSize))
  }

  private var menuDivider: some View {
    Divider()
      .padding(.horizontal, 10)
      .padding(.vertical, 4)
  }

  private func meterSection(_ row: GlanceViewModel.Row) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 12) {
        Text(row.label)
        Spacer(minLength: 12)
        Text(row.temperature)
      }
      .font(.system(size: 13))
      .padding(.horizontal, 15)
      .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)

      if row.isUnnamed {
        MenuInfo(text: "Unnamed")
      }
      MenuInfo(text: "Humidity \(row.humidity)  ·  Battery \(row.battery)")
      MenuInfo(text: "Dew point \(row.dewPoint)")
      MenuInfo(text: row.isStale ? "Heard \(row.heard)  ·  stale" : "Heard \(row.heard)")

      TextField(
        "Name",
        text: Binding(
          get: { row.name ?? "" },
          set: { model.registry.rename(row.id, to: $0) }
        )
      )
      .textFieldStyle(.plain)
      .font(.system(size: 13))
      .padding(.horizontal, 15)
      .frame(minHeight: 22)

      HStack(spacing: 2) {
        MenuCommand(title: PlaceRole.inside.title, checked: row.role == .inside, compact: true) {
          model.registry.assign(role: .inside, to: row.id)
        }
        MenuCommand(title: "Outside", checked: row.role == .outside, compact: true) {
          model.registry.assign(role: .outside, to: row.id)
        }
        MenuCommand(title: "No role", checked: row.role == nil, compact: true) {
          model.registry.assign(role: nil, to: row.id)
        }
      }
      .padding(.horizontal, 5)
      .frame(maxWidth: .infinity)
      MenuCommand(title: "Deselect") {
        model.registry.deselect(row.id)
      }
    }
  }
}
