import SwiftUI

@main
struct CampSensorsApp: App {
  @State private var model = AppModel()

  var body: some Scene {
    MenuBarExtra {
      PanelView(model: model)
    } label: {
      StatusLabel(glance: model.glance)
        .onAppear { model.start() }
    }
    .menuBarExtraStyle(.window)
  }
}
