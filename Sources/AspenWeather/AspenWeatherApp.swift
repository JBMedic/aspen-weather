import AppKit
import SwiftUI

@main
struct AspenWeatherApp: App {
    @NSApplicationDelegateAdaptor(AspenWeatherAppDelegate.self) private var appDelegate
    @StateObject private var store = WeatherStore()

    var body: some Scene {
        WindowGroup("Aspen Weather") {
            WeatherRootView()
                .environmentObject(store)
                .frame(minWidth: 1180, minHeight: 760)
                .background(MenuBarWeatherStatusConfigurator(store: store))
                .onAppear {
                    WeatherNotificationRouter.shared.install(store: store)
                }
                .onOpenURL { url in
                    if let destination = WeatherDeepLinkDestination(rawValue: url.absoluteString) {
                        store.route(destination)
                    }
                }
                .task {
                    await store.start()
                }
        }
        .commands {
            CommandMenu("Weather") {
                Button("Refresh Weather") {
                    Task { await store.refresh(reason: "menu") }
                }
                .keyboardShortcut("r", modifiers: [.command])

                Button("Search Locations") {
                    store.selectedSection = .savedLocations
                }
                .keyboardShortcut("f", modifiers: [.command])

                Divider()

                Button("Open Today") { store.route(.today) }
                    .keyboardShortcut("1", modifiers: [.command])
                Button("Open Radar") { store.route(.radar) }
                    .keyboardShortcut("2", modifiers: [.command])
                Button("Open Weather Replay") { store.route(.replay) }
                    .keyboardShortcut("3", modifiers: [.command])
                Button("Open Weather Journal") { store.route(.journal) }
                    .keyboardShortcut("4", modifiers: [.command])
            }
        }

        Window("Quick Glance", id: "quick-glance") {
            QuickGlanceWindowView()
                .environmentObject(store)
                .background(QuickGlanceWindowConfigurator(settings: store.desktopPresenceSettings))
                .frame(width: store.desktopPresenceSettings.quickGlanceDefaultMode == .compact ? 320 : 440, height: store.desktopPresenceSettings.quickGlanceDefaultMode == .compact ? 260 : 420)
        }
        .defaultSize(width: 340, height: 280)

        Settings {
            WeatherSettingsPage()
                .environmentObject(store)
                .frame(width: 760, height: 640)
        }
    }
}

final class AspenWeatherAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
}
