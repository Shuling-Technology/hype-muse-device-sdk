import HypeMuse
import SwiftUI

@main struct Demo: App {
  var body: some Scene {
    WindowGroup {
      NavigationView {
        BadgeDeviceView(partner: "swift_demo")
          .navigationBarHidden(true)
      }.navigationViewStyle(.stack)
    }
  }
}
