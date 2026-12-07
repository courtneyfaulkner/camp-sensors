import CampSensorsCore
import SwiftUI

struct StatusLabel: View {
  var glance: GlanceViewModel

  var body: some View {
    label
      .accessibilityLabel(glance.accessibilityDescription)
  }

  @ViewBuilder private var label: some View {
    if glance.showsThermometerOnly {
      Image(systemName: "thermometer.medium")
    } else {
      statusText
    }
  }

  private var statusText: Text {
    glance.segments.enumerated().reduce(Text("")) { result, item in
      let (index, segment) = item
      let separator = index == 0 ? Text("") : Text(" · ")
      let temperature = Text(segment.temperature)
        .foregroundStyle(segment.isStale ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
      return result + separator + Text("\(segment.label) ") + temperature
    }
  }
}
