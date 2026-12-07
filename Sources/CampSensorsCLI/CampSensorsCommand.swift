import ArgumentParser

@main
struct CampSensorsCommand: AsyncParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "camp-sensors",
    abstract: "Read SwitchBot Outdoor Meters from the terminal.",
    subcommands: [ReadCommand.self, CaptureCommand.self],
    defaultSubcommand: ReadCommand.self
  )
}
