import CoreLocation
import Flutter
import WidgetKit
import WatchConnectivity

final class IntegrationBridge: NSObject, WCSessionDelegate {
    static let shared = IntegrationBridge()
    private var channel: FlutterMethodChannel?
    func register(_ messenger: FlutterBinaryMessenger) {
        let channel = FlutterMethodChannel(name: "amud/integrations", binaryMessenger: messenger)
        self.channel = channel
        channel.setMethodCallHandler { [weak self] call, result in
            switch call.method {
            case "takePendingRoute":
                let route = AmudTimeline.defaults.string(forKey: "amudPendingRoute")
                AmudTimeline.defaults.removeObject(forKey: "amudPendingRoute")
                result(route)
            case "publishTimeline":
                guard let json = call.arguments as? String else { result(FlutterError(code: "timeline", message: "Invalid timeline", details: nil)); return }
                AmudTimeline.defaults.set(json, forKey: "amudTimeline")
                WidgetCenter.shared.reloadAllTimelines()
                self?.syncWatch(json)
                result(nil)
            default: result(FlutterMethodNotImplemented)
            }
        }
        FlutterEventChannel(name: "amud/heading", binaryMessenger: messenger).setStreamHandler(HeadingStream.shared)
        EditMenu.shared.register(messenger)
        DayPicker.register(messenger)
        NotificationCenter.default.addObserver(self, selector: #selector(openPrayer(_:)), name: Notification.Name("AmudOpenPrayer"), object: nil)
        if WCSession.isSupported() { WCSession.default.delegate = self; WCSession.default.activate() }
        if #available(iOS 16.0, *) { AmudAppShortcuts.updateAppShortcutParameters() }
    }
    @objc private func openPrayer(_ notification: Notification) {
        guard let route = notification.object as? String else { return }
        channel?.invokeMethod("openRoute", arguments: route)
    }
    private func syncWatch(_ json: String) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated,
              WCSession.default.isPaired, WCSession.default.isWatchAppInstalled else { return }
        // File transfers avoid WatchConnectivity's small application-context
        // limit and deliver the full offline timeline and dated siddur.
        do {
            let file = FileManager.default.temporaryDirectory.appendingPathComponent("amud-\(UUID().uuidString).json")
            try json.data(using: .utf8)!.write(to: file, options: .atomic)
            for transfer in WCSession.default.outstandingFileTransfers {
                let old = transfer.file.fileURL
                transfer.cancel()
                try? FileManager.default.removeItem(at: old)
            }
            WCSession.default.transferFile(file, metadata: ["kind": "amudTimeline"])
        } catch { }

    }
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if let json = AmudTimeline.defaults.string(forKey: "amudTimeline") { syncWatch(json) }
    }
    func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: Error?) {
        try? FileManager.default.removeItem(at: fileTransfer.file.fileURL)
    }
    func sessionWatchStateDidChange(_ session: WCSession) {
        if let json = AmudTimeline.defaults.string(forKey: "amudTimeline") { syncWatch(json) }
    }
    func sessionDidBecomeInactive(_ session: WCSession) { }
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
}

/// The way the phone faces, for the reader's compass: degrees from true
/// north (magnetic north until Location Services gives a fix).
final class HeadingStream: NSObject, FlutterStreamHandler, CLLocationManagerDelegate {
    static let shared = HeadingStream()
    private let manager = CLLocationManager()
    private var sink: FlutterEventSink?
    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        guard CLLocationManager.headingAvailable() else {
            events(FlutterEndOfEventStream)
            return FlutterError(code: "unavailable", message: "No compass on this device", details: nil)
        }
        sink = events
        manager.delegate = self
        manager.headingFilter = 1
        manager.startUpdatingHeading()
        return nil
    }
    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        manager.stopUpdatingHeading()
        sink = nil
        return nil
    }
    func locationManager(_ manager: CLLocationManager, didUpdateHeading heading: CLHeading) {
        let degrees = heading.trueHeading >= 0 ? heading.trueHeading : heading.magneticHeading
        sink?(["heading": degrees, "calibrate": heading.headingAccuracy < 0 || heading.headingAccuracy > 25])
    }
    // The figure-eight prompt is the reader's own hint, not a system sheet.
    func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool { false }
}

/// iOS's own edit menu for text selected in the reader (lib/core/native_edit_menu.dart).
/// Flutter's SystemContextMenu needs a text field that is first responder;
/// this shows a UIEditMenuInteraction on the Flutter view itself, with the
/// buttons Dart sends, and tells Dart which was pressed or that it closed.
/// Each menu has the id Dart gave it, so a menu replaced by the next one
/// (the selection moved) doesn't report the old one closing.
final class EditMenu: NSObject {
    static let shared = EditMenu()
    private var channel: FlutterMethodChannel?
    private var interaction: AnyObject?
    private weak var host: UIView?
    private var rect = CGRect.zero
    private var titles: [String] = []
    private var shownId = 0

    func register(_ messenger: FlutterBinaryMessenger) {
        let channel = FlutterMethodChannel(name: "amud/edit_menu", binaryMessenger: messenger)
        self.channel = channel
        channel.setMethodCallHandler { [weak self] call, result in
            guard let self = self else { result(nil); return }
            let args = call.arguments as? [String: Any] ?? [:]
            switch call.method {
            case "show":
                if #available(iOS 16.0, *) { result(self.show(args)) } else { result(false) }
            case "hide":
                if #available(iOS 16.0, *), (args["id"] as? Int) == self.shownId { self.hide() }
                result(nil)
            case "lookUp":
                self.lookUp(args["text"] as? String ?? "", at: Self.rect(args["rect"]))
                result(nil)
            case "share":
                self.share(args["text"] as? String ?? "", at: Self.rect(args["rect"]))
                result(nil)
            default: result(FlutterMethodNotImplemented)
            }
        }
    }

    private static func rect(_ value: Any?) -> CGRect {
        guard let r = value as? [String: Any] else { return .zero }
        func n(_ k: String) -> CGFloat { CGFloat((r[k] as? NSNumber)?.doubleValue ?? 0) }
        return CGRect(x: n("x"), y: n("y"), width: n("width"), height: n("height"))
    }

    /// The Flutter view: the key window's root view controller's view.
    private var flutterController: UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.flatMap { $0.windows }
        return (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
    }

    /// Where a sheet can be presented from: whatever is on top.
    private var topController: UIViewController? {
        var top = flutterController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }

    @available(iOS 16.0, *)
    private func show(_ args: [String: Any]) -> Bool {
        guard let view = flutterController?.view, let id = args["id"] as? Int, let titles = args["items"] as? [String], !titles.isEmpty else { return false }
        let menu: UIEditMenuInteraction
        if let existing = interaction as? UIEditMenuInteraction, host === view {
            menu = existing
        } else {
            if let old = interaction as? UIEditMenuInteraction { host?.removeInteraction(old) }
            menu = UIEditMenuInteraction(delegate: self)
            view.addInteraction(menu)
            interaction = menu
            host = view
        }
        rect = Self.rect(args["rect"])
        self.titles = titles
        shownId = id
        let config = UIEditMenuConfiguration(identifier: NSNumber(value: id), sourcePoint: CGPoint(x: rect.midX, y: rect.minY))
        menu.presentEditMenu(with: config)
        return true
    }

    @available(iOS 16.0, *)
    private func hide() {
        (interaction as? UIEditMenuInteraction)?.dismissMenu()
    }

    private func lookUp(_ text: String, at rect: CGRect) {
        guard !text.isEmpty, let top = topController else { return }
        let dictionary = UIReferenceLibraryViewController(term: text)
        if let popover = dictionary.popoverPresentationController {
            popover.sourceView = flutterController?.view
            popover.sourceRect = rect
        }
        top.present(dictionary, animated: true)
    }

    private func share(_ text: String, at rect: CGRect) {
        guard !text.isEmpty, let top = topController else { return }
        let sheet = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        if let popover = sheet.popoverPresentationController {
            popover.sourceView = flutterController?.view
            popover.sourceRect = rect
        }
        top.present(sheet, animated: true)
    }
}

@available(iOS 16.0, *)
extension EditMenu: UIEditMenuInteractionDelegate {
    func editMenuInteraction(_ interaction: UIEditMenuInteraction, menuFor configuration: UIEditMenuConfiguration,
                             suggestedActions: [UIMenuElement]) -> UIMenu? {
        let id = (configuration.identifier as? NSNumber)?.intValue ?? shownId
        let actions = titles.enumerated().map { index, title in
            UIAction(title: title) { [weak self] _ in
                self?.channel?.invokeMethod("pressed", arguments: ["id": id, "item": index])
            }
        }
        return UIMenu(children: actions)
    }

    func editMenuInteraction(_ interaction: UIEditMenuInteraction, targetRectFor configuration: UIEditMenuConfiguration) -> CGRect {
        rect
    }

    func editMenuInteraction(_ interaction: UIEditMenuInteraction, willDismissMenuFor configuration: UIEditMenuConfiguration,
                             animator: UIEditMenuInteractionAnimating) {
        guard let id = (configuration.identifier as? NSNumber)?.intValue else { return }
        channel?.invokeMethod("hidden", arguments: ["id": id])
    }
}

/// A day picked in UIKit's calendar, in a sheet of its own
/// (showNativeDatePicker in lib/core/native.dart). It isn't a view inside a
/// Flutter sheet: there the calendar was measured and laid out again on each
/// frame of the sheet's way up. Days go both ways as "2026-12-24", in the
/// civil calendar whatever the phone's own calendar and time zone are.
final class DayPicker: UIViewController, UIAdaptivePresentationControllerDelegate {
    private static weak var shown: DayPicker?

    static func register(_ messenger: FlutterBinaryMessenger) {
        FlutterMethodChannel(name: "amud/date_picker", binaryMessenger: messenger).setMethodCallHandler { call, result in
            guard call.method == "show" else { result(FlutterMethodNotImplemented); return }
            guard let args = call.arguments as? [String: Any], let top = topController else {
                result(FlutterError(code: "unavailable", message: "Nowhere to show the calendar", details: nil)); return
            }
            // A second tap while the first sheet is on its way.
            if shown != nil { result(nil); return }
            let picker = DayPicker(args, result)
            let sheet = UINavigationController(rootViewController: picker)
            sheet.overrideUserInterfaceStyle = args["dark"] as? Bool == true ? .dark : .light
            sheet.modalPresentationStyle = .formSheet
            sheet.preferredContentSize = CGSize(width: 380, height: 460)
            sheet.presentationController?.delegate = picker
            if let detents = sheet.sheetPresentationController {
                if #available(iOS 16.0, *) {
                    detents.detents = [.custom { context in min(460, context.maximumDetentValue) }]
                } else {
                    detents.detents = [.medium(), .large()]
                }
            }
            shown = picker
            top.present(sheet, animated: true)
        }
    }

    private static var topController: UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.flatMap { $0.windows }
        var top = (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
        while let next = top?.presentedViewController, !next.isBeingDismissed { top = next }
        return top
    }

    private let args: [String: Any]
    private var result: FlutterResult?
    private let picker = UIDatePicker()
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }()

    init(_ args: [String: Any], _ result: @escaping FlutterResult) {
        self.args = args
        self.result = result
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { nil }

    /// Noon, so a change of clocks doesn't move the day.
    private func date(_ key: String) -> Date? {
        let n = (args[key] as? String ?? "").split(separator: "-").compactMap { Int($0) }
        guard n.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: n[0], month: n[1], day: n[2], hour: 12))
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = args["title"] as? String
        if let argb = (args["tint"] as? NSNumber)?.uint32Value {
            func part(_ shift: UInt32) -> CGFloat { CGFloat((argb >> shift) & 0xFF) / 255 }
            navigationController?.view.tintColor = UIColor(red: part(16), green: part(8), blue: part(0), alpha: 1)
        }
        let cancel = UIBarButtonItem(title: args["cancel"] as? String, style: .plain, target: self, action: #selector(cancelled))
        let done = UIBarButtonItem(title: args["done"] as? String, style: .done, target: self, action: #selector(chosen))
        navigationItem.leftBarButtonItem = cancel
        navigationItem.rightBarButtonItem = done
        // Below iOS 26 a sheet has no colour of its own.
        if #unavailable(iOS 26.0) { view.backgroundColor = .systemBackground }

        var locale = Calendar(identifier: .gregorian)
        locale.timeZone = calendar.timeZone
        if let tag = args["locale"] as? String { picker.locale = Locale(identifier: tag); locale.locale = picker.locale }
        picker.calendar = locale
        picker.datePickerMode = .date
        picker.preferredDatePickerStyle = .inline
        picker.minimumDate = date("first")
        picker.maximumDate = date("last")
        if let day = date("day") { picker.date = day }
        picker.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(picker)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            picker.topAnchor.constraint(equalTo: safe.topAnchor),
            picker.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
            picker.leadingAnchor.constraint(greaterThanOrEqualTo: safe.leadingAnchor, constant: 8),
            picker.widthAnchor.constraint(lessThanOrEqualToConstant: 420),
        ])
        let wide = picker.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 12)
        wide.priority = .defaultHigh
        wide.isActive = true
    }

    private func answer(_ day: String?) {
        result?(day)
        result = nil
    }

    @objc private func cancelled() {
        answer(nil)
        dismiss(animated: true)
    }

    @objc private func chosen() {
        let d = calendar.dateComponents([.year, .month, .day], from: picker.date)
        answer(String(format: "%04d-%02d-%02d", d.year ?? 0, d.month ?? 0, d.day ?? 0))
        dismiss(animated: true)
    }

    // Swiped away.
    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) { answer(nil) }

    deinit { result?(nil) }
}
