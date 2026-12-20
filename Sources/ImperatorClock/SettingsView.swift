import AppKit
import ClockCore
import Observation
import ServiceManagement
import SwiftUI

/// The menu bar popover, laid out the way the Imperator apps brandbook asks a
/// popover app to be laid out: header, divider, scrolling content, divider,
/// footer, 340pt wide, forced dark, brand red instead of the system accent.
struct SettingsView: View {
    @ObservedObject var settings: ClockSettings
    /// Closes the popover. The About panel is centred on screen while the
    /// popover hangs off the menu bar, and leaving both up means the user has
    /// two things to dismiss instead of one.
    var dismissPopover: () -> Void = {}
    /// Tells the panel to measure its content again. `MenuBarPanel` sizes
    /// itself once, when it opens, so a body that grows or shrinks while it is
    /// up has to say so. The Updates accordion is the only thing here that does.
    var layoutChanged: () -> Void = {}

    static let width: CGFloat = 340

    /// The daily update check. Read here rather than from `UpdateChecker`
    /// itself so the switch writes straight through to the same defaults key
    /// the checker reads.
    @AppStorage(UpdateChecker.enabledKey) private var checkForUpdates: Bool = true
    /// Closed until the first time an update turns up. State, not storage: it
    /// opens once per launch and a user who closes it again is not fought.
    @State private var updatesExpanded = false
    @State private var autoExpanded = false

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            VStack(alignment: .leading, spacing: 16) {
                if settings.writeFailed { writeFailureNotice }
                preview
                colourSection
                glowSection
                hourSection
            }
            // Brandbook 4.1: every band 16pt at the sides, 12pt above and below.
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            Divider()
            updatesAccordion
            Divider()
            footer
        }
        .frame(width: SettingsView.width)
        // No scroll view and no height cap: the popover is exactly as tall as
        // what is in it.
        .fixedSize(horizontal: false, vertical: true)
        .background(AppColors.popoverBackground)
    }

    // MARK: - Header and footer

    private var header: some View {
        HStack(alignment: .center, spacing: 8) {
            // The app's own menu bar glyph at 16pt, left of the name, the way
            // imperator-free-games and the other popover apps do it. Brandbook
            // 16.1 keeps the sigil out of the header; this is the app's icon,
            // not the sigil.
            Image(nsImage: SettingsView.headerIcon)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 18, height: 18)
                .foregroundStyle(.white)
                // Brandbook 9.1: the 18pt canvas holds the 16 x 12 frame with
                // 1pt of empty margin at the sides (measured), so the glyph is
                // pulled out by it: 16pt from the panel edge and 8pt from the
                // name as drawn. Pulled in by 1pt above and below as well, so
                // the header band is 40pt like every other.
                .padding(-1)
            Text("Imperator WidgetClock")
                .font(.headline)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    /// Drawn once at the menu bar size, then scaled to the header. The header
    /// is rebuilt on every settings change and the glyph never varies.
    ///
    /// Drawn at 18 and shown at 18, not drawn at 16. The icon's frame is inset
    /// inside its canvas, so asking for a 16pt canvas shrinks the frame to 14
    /// and rounds the colon's dots down to a point each: in the header that
    /// read as a cramped box with two specks.
    ///
    /// 18 rather than 16 because `resizable()` does not keep a symbol's own
    /// padding: imperator-finder-terminal puts `apple.terminal` in a 16pt frame
    /// that way and its glyph inks 16.0 x 12.5 pt, measured in the live panel.
    /// This canvas carries 1pt of padding around a 16 x 12 frame, so shown at
    /// 18 it inks the same 16 x 12 and lands on whole points while doing it.
    private static let headerIcon = StatusItemIcon.make(size: 18)

    private var footer: some View {
        HStack {
            LaunchAtLoginToggle()
            Spacer()
            // Brandbook 10.1 puts About next to Quit and names it "About
            // Imperator WidgetClock". The row already carries the login toggle
            // inside 340pt, so the full name is the tooltip and the button
            // reads "About", the way the other popover apps do it.
            Button {
                dismissPopover()
                AboutPanel.show()
            } label: {
                Text("About").font(.caption)
            }
            .buttonStyle(PressedButtonStyle())
            .help("About Imperator WidgetClock")
            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Text("Quit").font(.caption)
            }
            .buttonStyle(PressedButtonStyle())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    /// Shown only when the shared file could not be written. Without it a
    /// failed write looks exactly like a working one, which is how the macOS 27
    /// breakage stayed invisible.
    private var writeFailureNotice: some View {
        Text("Could not save to \(SharedStore.directory.path). The widget will "
             + "keep showing its last saved settings.")
            .font(.system(size: 10))
            // `.primary`, not brand red, for the same reason the update status
            // is: #A01818 draws rgb(147,39,33) over this panel's rgb(81,81,81)
            // and measures 1.04:1 against the 4.5:1 WCAG AA wants. A warning
            // nobody can read is worse than a warning without a colour.
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Sections

    private var colourSection: some View {
        section("Colour") {
            VStack(alignment: .leading, spacing: 8) {
                // Spaced like the choice buttons below them (7.20).
                HStack(spacing: 6) {
                    ForEach(ClockSkin.presets, id: \.self) { skin in
                        let swatch = ClockStyle(skin: skin, neon: false)
                        SkinSwatch(color: swatch.flatLitColor,
                                   help: skin.displayName,
                                   isSelected: settings.skin == skin,
                                   components: swatch.flatLitComponents) {
                            settings.skin = skin
                        }
                    }
                    // The sixth swatch is the colour well itself: clicking it
                    // opens the system colour picker and selects the custom
                    // skin, so there is one control rather than a swatch that
                    // has to be armed before a separate picker means anything.
                    let custom = ClockStyle(skin: .custom, neon: false,
                                            customHex: settings.customHex)
                    SkinSwatch(color: custom.flatLitColor,
                               help: "Pick any colour",
                               isSelected: settings.skin == .custom,
                               components: custom.flatLitComponents,
                               showsPen: true) {
                        openColorPanel()
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("The swatch with the pen opens the colour wheel. Pick any colour you like.")
                    // The widget is never told about the dimming, and cannot
                    // read the setting either. This app can, so DimWatch reads
                    // it and the face switches itself. Greyscale maps a colour
                    // to its luminance and blue's is 0.07, so the alternative
                    // was a black rectangle.
                    Text("With Dim widgets on desktop turned on, macOS draws the widget "
                         + "in greyscale, which turns a colour into its grey. The face "
                         + "renders white while that is on and picks your colour back up "
                         + "when you turn it off.")
                }
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var glowSection: some View {
        section("Glow") {
            VStack(alignment: .leading, spacing: 8) {
                BrandToggle("Neon glow", isOn: $settings.neon)
            }
        }
    }

    private var hourSection: some View {
        section("Hours") {
            HourFormatPicker(selection: $settings.hourFormat)
        }
    }

    /// The update check, behind an `UPDATES` accordion as the last band of the
    /// body, per brandbook 7.4. A panel with no settings window gives it two
    /// rows and no more, and it starts closed because the version number and the
    /// daily-check switch are not what anyone opened the panel for.
    ///
    /// It opens itself the first time an update is waiting. That is not
    /// optional: with notifications denied, or never answered, this row is the
    /// only place the user can see a release is out.
    ///
    /// No animation, and this is the one place the accordion rule does not
    /// apply. `MenuBarPanel` resizes its window instantly, so a fade here would
    /// leave the panel standing open around an empty gap for 0.2 s while the
    /// rows came in.
    private var updatesAccordion: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                updatesExpanded.toggle()
                layoutChanged()
            } label: {
                HStack {
                    // Stays .secondary whatever the status, as brandbook 7.4
                    // requires. Measured on the real panel #A01818 draws
                    // rgb(147,39,33) over the material's rgb(81,81,81): 1.04:1
                    // against the 4.5:1 WCAG AA asks for small text. The
                    // chevron and the opened rows are what say there is news.
                    Text("Updates".uppercased())
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.secondary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(updatesExpanded ? 90 : 0))
                }
                .expandTapTarget()
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, updatesExpanded ? 0 : 12)

            if updatesExpanded {
                updateRows
                    .padding(.top, 12)
                    .padding(.bottom, 12)
            }
        }
        .onChange(of: UpdateChecker.shared.status) { _, status in
            if case .available = status, !autoExpanded {
                autoExpanded = true
                updatesExpanded = true
            }
            // After the state has flipped, so the panel measures the body it is
            // about to show and not the one it is leaving.
            layoutChanged()
        }
    }

    /// Two rows: the label with the switch, then the status with Check Now. Both
    /// at `.caption`, the size the footer uses, and the status stays one line so
    /// pressing Check Now never changes the height by itself.
    private var updateRows: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Text("Check for updates")
                    .font(.caption)
                Spacer()
                // Scaled from the trailing edge. `scaleEffect` shrinks the
                // drawing and not the layout frame, so a centre-anchored switch
                // sits about 12 pt in from the edge it is aligned to.
                Toggle("", isOn: $checkForUpdates)
                    .toggleStyle(.switch)
                    .tint(AppColors.brand)
                    .scaleEffect(0.55, anchor: .trailing)
                    .labelsHidden()
                    .onChange(of: checkForUpdates) { _, on in
                        if on { UpdateChecker.shared.checkIfDue() }
                    }
            }
            // Brandbook 7.2: the switch keeps a 24pt layout height; the row is
            // held to 16pt. No hover dimming (7.1).
            .frame(height: 16)
            HStack(spacing: 8) {
                Text(updateStatus)
                    .font(.caption)
                    .foregroundStyle(UpdateChecker.shared.available == nil
                                     ? AnyShapeStyle(.secondary)
                                     : AnyShapeStyle(.primary))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
                if let update = UpdateChecker.shared.available {
                    Button {
                        UpdateChecker.open(update.page)
                    } label: {
                        Text("Download").font(.caption)
                    }
                    .buttonStyle(PressedButtonStyle())
                    .help("Open the release page for \(update.version)")
                }
                Button {
                    Task { await UpdateChecker.shared.check() }
                } label: {
                    Text("Check Now").font(.caption)
                }
                .buttonStyle(PressedButtonStyle())
                .disabled(UpdateChecker.shared.status == .checking)
            }
        }
        .padding(.horizontal, 16)
    }

    /// One line, whatever the checker is doing. The version is in every case
    /// because the panel has nowhere else that says which build this is.
    private var updateStatus: String {
        let current = UpdateChecker.currentVersion
        switch UpdateChecker.shared.status {
        case .idle: return "Version \(current)"
        case .checking: return "Checking…"
        case .upToDate: return "Up to date, version \(current)"
        case .failed: return "Could not reach GitHub"
        case .available(let release): return "Version \(release.version) is available"
        }
    }

    // MARK: - Custom colour

    /// Picking a colour also selects the custom swatch: choosing a colour and
    /// then not seeing it is the single most confusing thing this panel can do.
    private func applyCustom(_ hex: String) {
        settings.customHex = hex
        settings.skin = .custom
    }

    /// The custom swatch is the button that opens the picker, so one click both
    /// selects the custom skin and puts the wheel on screen.
    private func openColorPanel() {
        settings.skin = .custom
        let c = ClockSkin.components(fromHex: settings.customHex)
        let current = NSColor(srgbRed: c.red, green: c.green, blue: c.blue, alpha: 1)
        ColorPanelController.shared.present(current: current) { picked in
            let rgb = picked.usingColorSpace(.sRGB) ?? .white
            applyCustom(ClockSkin.hex(fromComponents: (Double(rgb.redComponent),
                                                       Double(rgb.greenComponent),
                                                       Double(rgb.blueComponent))))
        }
    }

    private var preview: some View {
        ClockFaceView(
            reading: ClockReading(digits: [0, 6, 5, 3]),
            style: settings.style
        )
        .padding(12)
        .frame(height: 92)
        .frame(maxWidth: .infinity)
        // The panel's own corner, not the widget's: 16.75 pt continuous, the
        // corner macOS 27.3 draws on its menu bar panels, against the widget's
        // 30. The card is seen inside the panel's corner rather than next to
        // the widget; at 30 it bulged against the frame holding it.
        .background(
            RoundedRectangle(cornerRadius: ClockStyle.panelCornerRadius,
                             style: .continuous)
                .fill(ClockStyle.faceBackground)
        )
    }

    @ViewBuilder
    private func section<Content: View>(_ title: String,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
            content()
        }
    }
}

/// Brandbook 7.20: the hour formats as choice buttons across the full width,
/// the chosen one filled in brand red. Not `.pickerStyle(.segmented)`, which
/// sizes itself to its widest label and centres what is left over.
struct HourFormatPicker: View {
    @Binding var selection: ClockHourFormat

    var body: some View {
        HStack(spacing: 6) {
            ForEach(ClockHourFormat.allCases, id: \.self) { format in
                SegmentButton(label: format.displayName, selected: selection == format) {
                    selection = format
                }
            }
        }
    }
}

/// Brandbook 7.20, copied: one button of a choice row. 12pt semibold whether
/// chosen or not, 6pt above and below, 6pt corner. No hover; 0.20 while pressed.
struct SegmentButton: View {
    let label: String
    let selected: Bool
    let action: () -> Void

    /// The 12pt semibold line and the 6pt above and below it. The colour
    /// swatches take the same, so the two rows are the same height.
    static let font = Font.system(size: 12, weight: .semibold)
    static let verticalPadding: CGFloat = 6
    static let cornerRadius: CGFloat = 6

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(Self.font)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Self.verticalPadding)
        }
        .buttonStyle(SegmentStyle(selected: selected))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct SegmentStyle: ButtonStyle {
    let selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        let fill: Color = selected
            ? AppColors.brand
            : Color.white.opacity(configuration.isPressed ? 0.20 : 0.10)
        configuration.label
            .foregroundStyle(selected ? Color.white : Color.primary)
            .background(RoundedRectangle(cornerRadius: SegmentButton.cornerRadius, style: .continuous).fill(fill))
            .contentShape(RoundedRectangle(cornerRadius: SegmentButton.cornerRadius, style: .continuous))
    }
}

/// A colour swatch: the corner and the height of the choice buttons (7.20),
/// decided by Goran on 2026-12-19, so the colour row and the hour row read as
/// one set of buttons. The custom swatch shows the colour picked with its pen.
struct SkinSwatch: View {
    let color: Color
    let help: String
    let isSelected: Bool
    /// The fill as components, so the border can be inked against it. Every
    /// swatch passes this.
    var components: (red: Double, green: Double, blue: Double)?
    /// Only the swatch that opens the colour wheel carries a pen. Five swatches
    /// that only select and a sixth that also edits look identical until you
    /// click one, and a pen on a preset would promise an edit that is not there.
    var showsPen: Bool = false
    let action: () -> Void

    init(color: Color,
         help: String,
         isSelected: Bool,
         components: (red: Double, green: Double, blue: Double)? = nil,
         showsPen: Bool = false,
         action: @escaping () -> Void) {
        self.color = color
        self.help = help
        self.isSelected = isSelected
        self.components = components
        self.showsPen = showsPen
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            // As tall as a choice button by construction: the same invisible
            // 12pt semibold line with the same padding above and below.
            Text(" ")
                .font(SegmentButton.font)
                .foregroundStyle(.clear)
                .frame(maxWidth: .infinity)
                .padding(.vertical, SegmentButton.verticalPadding)
                .background(
                    RoundedRectangle(cornerRadius: SegmentButton.cornerRadius, style: .continuous)
                        .fill(color)
                )
                .overlay(pen)
                // Selection is the glow, not a border. A white border vanished
                // on the Classic White swatch, and brandbook 13's glow reads on
                // every fill because it sits outside the swatch.
                .overlay(
                    RoundedRectangle(cornerRadius: SegmentButton.cornerRadius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                        .opacity(isSelected ? 0 : 1)
                )
                .shadow(color: isSelected ? color.opacity(0.9) : .clear, radius: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(help)
        .help(help)
    }

    @ViewBuilder
    private var pen: some View {
        if showsPen, let components {
            // Black on a pale colour, white on a dark one. A fixed ink would
            // disappear at one end of the wheel or the other.
            Image(systemName: "pencil")
                .font(.system(size: 11))
                .foregroundStyle(PenIcon.ink(on: components))
        }
    }
}

/// Brandbook 7.2: every popover app carries this in its footer.
/// Brandbook 7.2: the login item behind the Open at Login switch, one shared value.
@MainActor
@Observable
final class LaunchAtLogin {
    static let shared = LaunchAtLogin()

    private(set) var isEnabled = SMAppService.mainApp.status == .enabled
    @ObservationIgnored private var observer: NSObjectProtocol?
    /// Each read takes a ticket, and only the newest may write: a read started before a
    /// click could otherwise land after it and turn the switch back.
    @ObservationIgnored private var generation = 0

    /// One observer for the whole app: each switch used to refresh on every activation.
    private init() {
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    /// Asks the login items service off the main thread; the answer lands on main.
    func refresh() {
        generation += 1
        let ticket = generation
        Task {
            let enabled = await Self.readStatus()
            guard ticket == generation, isEnabled != enabled else { return }
            isEnabled = enabled
        }
    }

    @concurrent
    nonisolated private static func readStatus() async -> Bool {
        return SMAppService.mainApp.status == .enabled
    }

    /// The click, and the only path that writes.
    func set(_ enabled: Bool) {
        isEnabled = enabled   // the switch follows the click at once
        let service = SMAppService.mainApp
        do {
            if enabled { try service.register() } else { try service.unregister() }
        } catch {}
        // A login item switched off in System Settings needs the user's approval there.
        if enabled, service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        refresh()   // what macOS did, not what was asked
    }
}

struct LaunchAtLoginToggle: View {
    private let login = LaunchAtLogin.shared

    var body: some View {
        let isOn = login.isEnabled
        // Brandbook 7.2: 8pt from the label to the drawn switch, scaled from the
        // label's side.
        HStack(spacing: 8) {
            Text("Open at Login")
                .font(.caption)
            // A binding with an action, never onChange: the click is the only write.
            Toggle("", isOn: Binding(get: { isOn }, set: { login.set($0) }))
                .toggleStyle(.switch)
                .scaleEffect(0.55, anchor: .leading)
                .tint(AppColors.brand)
                .labelsHidden()
        }
        // The switch keeps a 24pt layout height; the row is held to 16pt (7.2).
        .frame(height: 16)
        // Login Items can change in System Settings: read macOS again whenever it shows.
        .onAppear { login.refresh() }
    }
}
