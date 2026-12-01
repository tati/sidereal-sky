import Flutter
import MapKit
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "CitySearchPlugin") {
      CitySearchPlugin.register(with: registrar)
    }
  }
}

/// Birth city search backed by Apple Maps (MapKit).
///
/// - `suggest {query}` → `[{title, subtitle}]` type-ahead suggestions.
/// - `resolve {title, subtitle}` → `{name, region, country, lat, lon, tz}`.
///
/// Needs no location permission: it searches by name and never reads the
/// device's location. Typed text goes to Apple, not to us.
final class CitySearchPlugin: NSObject, FlutterPlugin, MKLocalSearchCompleterDelegate {
  private let completer = MKLocalSearchCompleter()
  private var pendingSuggest: FlutterResult?
  private var latestResults: [MKLocalSearchCompletion] = []

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "sidereal_sky/city_search", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(CitySearchPlugin(), channel: channel)
  }

  override init() {
    super.init()
    completer.delegate = self
    completer.resultTypes = .address  // places, not businesses or points of interest
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "suggest":
      suggest(query: args["query"] as? String ?? "", result: result)
    case "resolve":
      resolve(
        title: args["title"] as? String ?? "",
        subtitle: args["subtitle"] as? String ?? "",
        result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Suggestions

  private func suggest(query: String, result: @escaping FlutterResult) {
    // A newer query replaces an older one that hasn't answered yet.
    if let superseded = pendingSuggest {
      pendingSuggest = nil
      superseded([])
    }
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else {
      result([])
      return
    }
    pendingSuggest = result
    if completer.queryFragment == trimmed {
      deliverSuggestions()  // MapKit won't call back for an unchanged query
    } else {
      completer.queryFragment = trimmed
    }
  }

  func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
    latestResults = completer.results
    deliverSuggestions()
  }

  func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
    guard let pending = pendingSuggest else { return }
    pendingSuggest = nil
    if let mkError = error as? MKError, mkError.code == .placemarkNotFound {
      latestResults = []
      pending([])  // no matches is not an error
    } else {
      pending(FlutterError(code: "search_failed", message: error.localizedDescription, details: nil))
    }
  }

  private func deliverSuggestions() {
    guard let pending = pendingSuggest else { return }
    pendingSuggest = nil
    pending(latestResults.prefix(12).map { ["title": $0.title, "subtitle": $0.subtitle] })
  }

  // MARK: - Resolving a suggestion to coordinates and a time zone

  private func resolve(title: String, subtitle: String, result: @escaping FlutterResult) {
    let request: MKLocalSearch.Request
    if let match = latestResults.first(where: { $0.title == title && $0.subtitle == subtitle }) {
      request = MKLocalSearch.Request(completion: match)
    } else {
      request = MKLocalSearch.Request()
      request.naturalLanguageQuery = [title, subtitle].filter { !$0.isEmpty }.joined(separator: ", ")
    }
    request.resultTypes = .address

    MKLocalSearch(request: request).start { response, error in
      guard let item = response?.mapItems.first else {
        result(
          FlutterError(
            code: "not_found",
            message: error?.localizedDescription ?? "No matching place.",
            details: nil))
        return
      }
      let placemark = item.placemark
      result([
        "name": placemark.locality ?? item.name ?? title,
        "region": placemark.administrativeArea ?? "",
        "country": placemark.country ?? "",
        "lat": placemark.coordinate.latitude,
        "lon": placemark.coordinate.longitude,
        "tz": item.timeZone?.identifier ?? "",  // empty: Dart reports "no time zone"
      ])
    }
  }
}
