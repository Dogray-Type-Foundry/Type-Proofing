import ProofCore
import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif
import UniformTypeIdentifiers

// MARK: - InspectorGroup

struct InspectorGroup<Content: View>: View {
    let icon: String
    let title: String
    let onReset: (() -> Void)?
    @State private var isExpanded = true
    @ViewBuilder let content: () -> Content

    init(icon: String, title: String, onReset: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.icon = icon
        self.title = title
        self.onReset = onReset
        self.content = content
    }

    var body: some View {
        VStack(spacing: 0) {
            Button(action: { withAnimation(.easeInOut(duration: 0.2)) { isExpanded.toggle() } }) {
                HStack(spacing: 8) {
                    Image(systemName: icon)
                    Text(title)
                        .font(.system(size: 11, weight: .medium))
                        .textCase(.uppercase)
                        .tracking(0.88)
                    Spacer()
                    if let onReset {
                        Button("reset", action: onReset)
                            .font(.caption.monospaced())
                            .foregroundStyle(.quaternary)
                    }
                    Image(systemName: "chevron.down")
                        .rotationEffect(isExpanded ? .zero : .degrees(-90))
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(alignment: .leading, spacing: 6) {
                    content()
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
        }
    }
}

// MARK: - SettingsPanelView

struct SettingsPanelView: View {
    @EnvironmentObject var proofs: ProofState
    @EnvironmentObject var fonts: FontState
    @EnvironmentObject var engine: ProofEngine
    @EnvironmentObject var annotations: AnnotationStore
    @State private var selectedTab: SettingsPanelTab = .settings

    private var frozenSelectedOption: ProofOption? {
        guard let option = proofs.selectedProofOption,
              annotations.isSectionFrozen(option.id) else { return nil }
        return option
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $selectedTab) {
                ForEach(SettingsPanelTab.allCases, id: \.self) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding([.horizontal, .top], 10)

            Divider()
                .padding(.top, 8)

            switch selectedTab {
            case .settings:
                if let option = frozenSelectedOption {
                    LockedSectionBanner(option: option)
                }
                settingsContent
                    .disabled(frozenSelectedOption != nil)
            case .diagnostics:
                DiagnosticsPanelView()
            }
        }
    }

    private var settingsContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let option = proofs.selectedProofOption {
                    let entry = proofs.selectedRegistryEntry
                    let settings = proofs.selectedProofSettings

                    Text(option.name)
                        .font(.headline)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)

                    // MARK: Typography Group (always shown)

                    InspectorGroup(icon: "textformat.size", title: "Typography") {
                        NumericSetting(
                            label: "Size",
                            value: settings.fontSize,
                            range: 4...200,
                            step: 1,
                            unit: "pt"
                        )

                        if option.baseType == "filtered_character_set" {
                            Toggle("Auto-size (fit category in one page)", isOn: settings.autoSize)
                                .checkboxToggleStyle()
                                .font(.caption)
                        } else if entry?.isMultiStyle ?? false {
                            Toggle("Auto-size (fit longest line)", isOn: settings.autoSize)
                                .checkboxToggleStyle()
                                .font(.caption)
                        }

                        if entry?.supportsLineHeight ?? false {
                            NumericSetting(
                                label: "Line Height",
                                value: settings.lineHeight,
                                range: 0.5...5.0,
                                step: 0.05,
                                unit: "em"
                            )
                        }

                        if entry?.supportsFormatting ?? false {
                            NumericSetting(
                                label: "Tracking",
                                value: settings.tracking,
                                range: -20...100,
                                step: 0.1
                            )
                        }
                    }

                    // MARK: Layout Group

                    if (entry?.supportsCols ?? false) || (entry?.supportsFormatting ?? false) {
                        Divider()

                        InspectorGroup(icon: "rectangle.split.3x1", title: "Layout") {
                            if entry?.supportsCols ?? false {
                                NumericSetting(
                                    label: "Columns",
                                    value: settings.columns,
                                    range: 1...6,
                                    step: 1
                                )
                                NumericSetting(
                                    label: "Column Gap",
                                    value: settings.columnGap,
                                    range: 0...100,
                                    step: 1,
                                    unit: "pt"
                                )
                            }

                            if entry?.supportsFormatting ?? false {
                                AlignmentPicker(alignment: settings.alignment)
                                DirectionPicker(direction: settings.direction)
                                if entry?.supportsHyphenation ?? false {
                                    Toggle("Hyphenation", isOn: settings.hyphenation)
                                        .toggleStyle(.switch)
                                        .controlSize(.small)
                                }
                                if fonts.anyFontSupportsOpbd {
                                    Toggle("Hanging Punctuation", isOn: settings.hangingPunctuation)
                                        .toggleStyle(.switch)
                                        .controlSize(.small)
                                }
                            }
                        }
                    }

                    // MARK: Paragraph Group

                    if (entry?.hasParagraphs ?? false) {
                        Divider()

                        InspectorGroup(icon: "text.alignleft", title: "Paragraph") {
                            NumericSetting(
                                label: "Paragraphs",
                                value: settings.paragraphs,
                                range: 1...20,
                                step: 1
                            )

                            if entry?.supportsFormatting ?? false {
                                NumericSetting(
                                    label: "Indent",
                                    value: settings.paragraphIndent,
                                    range: 0...10,
                                    step: 0.5,
                                    unit: "em"
                                )
                                NumericSetting(
                                    label: "Spacing",
                                    value: settings.paragraphSpace,
                                    range: 0...5,
                                    step: 0.1,
                                    unit: "em"
                                )
                            }
                        }
                    }

                    // MARK: Generative Language

                    if entry?.hasGenerativeText ?? false {
                        Divider()

                        InspectorGroup(icon: "globe", title: "Text Generation") {
                            Picker("Language", selection: settings.generativeLanguage) {
                                ForEach(WordSivBridge.availableVocabs) { vocab in
                                    Text(vocab.name).tag(vocab.key)
                                }
                            }
                            .labelsHidden()

                            // The Paragraph group already exposes this for proofs
                            // that have it; show it here for the rest so every
                            // text proof can control how much text is generated.
                            if !(entry?.hasParagraphs ?? false) {
                                NumericSetting(
                                    label: "Length (paragraphs)",
                                    value: settings.paragraphs,
                                    range: 1...20,
                                    step: 1
                                )
                            }

                            GenerationSlider(
                                label: "Sentence Length",
                                leading: "short", trailing: "long",
                                value: settings.wordsPerSentence,
                                range: 5...30
                            )

                            GenerationSlider(
                                label: "Paragraph Density",
                                leading: "sparse", trailing: "dense",
                                value: settings.sentencesPerParagraph,
                                range: 1...10
                            )

                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text("Word Diversity")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Text(String(format: "%.2f", settings.wordDiversity.wrappedValue))
                                        .font(.system(.caption, design: .monospaced))
                                        .foregroundStyle(.tertiary)
                                }
                                HStack(spacing: 6) {
                                    Text("Common")
                                        .font(.system(size: 9))
                                        .foregroundStyle(.tertiary)
                                    Slider(value: settings.wordDiversity, in: 0...1, step: 0.05)
                                        .controlSize(.small)
                                    Text("Diverse")
                                        .font(.system(size: 9))
                                        .foregroundStyle(.tertiary)
                                }
                            }

                            NumericSetting(
                                label: "Vocabulary Size",
                                value: settings.vocabularySize,
                                range: 0...10000,
                                step: 100
                            )

                            NumericSetting(
                                label: "Min Word Length",
                                value: settings.minWordLength,
                                range: 1...20,
                                step: 1
                            )

                            NumericSetting(
                                label: "Max Word Length",
                                value: settings.maxWordLength,
                                range: 0...30,
                                step: 1
                            )

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Focus Character")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                TextField("e.g. g", text: settings.biasChars)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(.body, design: .monospaced))
                                    // The engine needs both a character AND a
                                    // strength > 0; seed a working strength so
                                    // typing a character visibly does something.
                                    .onChange(of: settings.biasChars.wrappedValue) { newValue in
                                        if !newValue.isEmpty && settings.biasStrength.wrappedValue == 0 {
                                            settings.biasStrength.wrappedValue = 0.5
                                        }
                                    }
                            }

                            if !settings.biasChars.wrappedValue.isEmpty {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack {
                                        Text("Bias Strength")
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                        Text(String(format: "%.2f", settings.biasStrength.wrappedValue))
                                            .font(.system(.caption, design: .monospaced))
                                            .foregroundStyle(.tertiary)
                                    }
                                    Slider(value: settings.biasStrength, in: 0...1, step: 0.05)
                                        .controlSize(.small)
                                }
                            }
                        }
                    }

                    // MARK: Arabic-script generated text (language, positional words)

                    if let ownLanguage = entry?.arabicLanguage {
                        Divider()

                        InspectorGroup(icon: "globe", title: "Text Generation") {
                            // generativeLanguage stays at the Latin default
                            // until a language is picked: the proof's own then.
                            Picker("Language", selection: Binding(
                                get: {
                                    let chosen = settings.generativeLanguage.wrappedValue
                                    return WordSivBridge.arabicScriptVocabs.contains { $0.key == chosen } ? chosen : ownLanguage
                                },
                                set: { settings.generativeLanguage.wrappedValue = $0 }
                            )) {
                                ForEach(WordSivBridge.arabicScriptVocabs) { vocab in
                                    Text(vocab.name).tag(vocab.key)
                                }
                            }
                            .labelsHidden()

                            if (entry?.defaultWordsPerForm ?? 0) > 0 {
                                NumericSetting(
                                    label: "Words per Form",
                                    value: settings.wordsPerForm,
                                    range: 1...12,
                                    step: 1
                                )

                                NumericSetting(
                                    label: "Min Word Length",
                                    value: settings.minWordLength,
                                    range: 1...20,
                                    step: 1
                                )

                                NumericSetting(
                                    label: "Max Word Length",
                                    value: settings.maxWordLength,
                                    range: 0...30,
                                    step: 1
                                )

                                Toggle("Initial forms", isOn: settings.formInitial)
                                    .checkboxToggleStyle()
                                Toggle("Medial forms", isOn: settings.formMedial)
                                    .checkboxToggleStyle()
                                Toggle("Final forms", isOn: settings.formFinal)
                                    .checkboxToggleStyle()
                            }
                        }
                    }

                    Divider()

                    // MARK: Remaining Sections (unchanged)

                    VStack(alignment: .leading, spacing: 10) {
                        if (entry?.hasCategories ?? false) || option.baseType == "substitution_overview" {
                            if entry?.hasCategories ?? false {
                                CategoryCheckboxes(categories: settings.categories)
                            }
                            if option.baseType == "substitution_overview" {
                                SubstitutionCheckboxes(
                                    features: settings.substitutionFeatures,
                                    fontPath: fonts.enabledFontPaths.first
                                )
                            }
                            Divider()
                        }

                        if option.baseType == "version_comparison" {
                            BaselineFontSection(
                                baselineFontPath: settings.baselineFontPath,
                                baselineFontBookmark: settings.baselineFontBookmark
                            )
                            Divider()
                            TextPresetsSection(customText: settings.customText, language: settings.generativeLanguage.wrappedValue)
                            VersionCustomTextSection(text: settings.customText)
                            Divider()
                        }

                        if let premade = entry?.premadeText {
                            PremadeTextSection(text: settings.customText, premade: premade)
                            Divider()
                        }

                        if entry?.hasCustomText ?? false {
                            if option.baseType == "custom_text" {
                                TextPresetsSection(customText: settings.customText, language: settings.generativeLanguage.wrappedValue)
                            }

                            CustomTextSection(
                                text: settings.customText,
                                markupEnabled: settings.markupEnabled,
                                generateOnce: settings.generateOnce,
                                showGenerateOnce: !(entry?.isMultiStyle ?? false),
                                // Only the Custom Text handler renders markup;
                                // multi-style would show a dead toggle.
                                showMarkup: !(entry?.isMultiStyle ?? false)
                            )

                            if !(entry?.isMultiStyle ?? false) && settings.generateOnce.wrappedValue {
                                DefaultFontPicker(
                                    defaultFontPath: settings.defaultFontPath,
                                    defaultFontAxisDict: settings.defaultFontAxisDict
                                )
                            }

                            // "Generate once" sets the text in one chosen
                            // font; otherwise in every style left checked.
                            if option.baseType == "custom_text" && !settings.generateOnce.wrappedValue {
                                CustomTextStyleList(enabledStyleIndices: settings.enabledStyleIndices)
                            }

                            Divider()
                        }

                        if entry?.isMultiStyle ?? false {
                            MultiStyleFontList(
                                enabledStyleIndices: settings.enabledStyleIndices
                            )
                            Toggle("Show fallback glyphs for missing characters", isOn: settings.showFallback)
                                .checkboxToggleStyle()
                            Divider()
                        }

                        if option.baseType == "paired_styles_paragraph_small" {
                            StylePairingSection(
                                pairingMode: settings.pairingMode,
                                manualPairings: settings.manualPairings
                            )
                            Divider()
                        }

                        if option.baseType != "substitution_overview" {
                            OTFeaturesSection(
                                features: settings.otFeatures,
                                isSpacingProof: option.baseType == "spacing_proof",
                                fontPath: fonts.enabledFontPaths.first
                            )
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)

                } else {
                    Text("Select a proof to see settings")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .softScrollEdgeEffect()
    }
}

private enum SettingsPanelTab: String, CaseIterable {
    case settings = "Settings"
    case diagnostics = "Diagnostics"
}

/// Pinned above the settings while the selected section is frozen; the
/// controls below it are disabled.
private struct LockedSectionBanner: View {
    let option: ProofOption
    @EnvironmentObject var annotations: AnnotationStore
    @State private var confirmClear = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.fill")
                .foregroundStyle(.orange)
            Text("Locked — this section has annotations")
                .font(.caption)
            Spacer()
            Button("Clear") { confirmClear = true }
                .font(.caption)
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.09))
        .confirmationDialog(
            "Clear annotations on “\(option.name)”?",
            isPresented: $confirmClear,
            titleVisibility: .visible
        ) {
            Button("Clear Annotations", role: .destructive) {
                withAnimation { annotations.clearSection(option.id) }
            }
        } message: {
            Text("Pencil drawings and notes on this section are discarded. The section unlocks.")
        }
    }
}

private struct DiagnosticsPanelView: View {
    @EnvironmentObject var engine: ProofEngine
    @State private var filter: DiagnosticFilter = .all

    private var filteredEvents: [DiagnosticEvent] {
        engine.diagnostics.filter { event in
            switch filter {
            case .all:
                return true
            case .errors:
                return event.level == "error"
            case .warnings:
                return event.level == "warning"
            case .debug:
                return event.level == "debug"
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle("Debug Mode", isOn: $engine.debugMode)
                .toggleStyle(.switch)
                .controlSize(.small)

            Picker("", selection: $filter) {
                ForEach(DiagnosticFilter.allCases, id: \.self) { filter in
                    Text(filter.rawValue).tag(filter)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            if filteredEvents.isEmpty {
                Text("No diagnostics")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(filteredEvents) { event in
                            DiagnosticRow(event: event)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .softScrollEdgeEffect()
            }
        }
        .padding()
    }
}

private enum DiagnosticFilter: String, CaseIterable {
    case all = "All"
    case errors = "Errors"
    case warnings = "Warnings"
    case debug = "Debug"
}

private struct DiagnosticRow: View {
    let event: DiagnosticEvent

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .foregroundStyle(color)
                Text(event.category)
                    .font(.caption)
                    .fontWeight(.semibold)
                Spacer()
                if !event.timestamp.isEmpty {
                    Text(event.timestamp)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            Text(event.message)
                .font(.caption)
                .fixedSize(horizontal: false, vertical: true)
            if let proofName = event.proofName, !proofName.isEmpty {
                Text(proofName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if let fontPath = event.fontPath, !fontPath.isEmpty {
                Text((fontPath as NSString).lastPathComponent)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.secondary.opacity(0.08))
        )
    }

    private var icon: String {
        switch event.level {
        case "error": return "xmark.octagon.fill"
        case "warning": return "exclamationmark.triangle.fill"
        case "debug": return "terminal"
        default: return "info.circle"
        }
    }

    private var color: Color {
        switch event.level {
        case "error": return .red
        case "warning": return .orange
        case "debug": return .purple
        default: return .secondary
        }
    }
}

// MARK: - PDFOutputSection

struct PDFOutputSection: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var output: OutputState
    @State private var showFolderPicker = false

    #if os(iOS)
    // The output policy is fixed on iPad: PDFs render into the app's
    // Documents folder and leave via Share/Files. No folder choice to make.
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("PDF Output")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text("Saved in the app's Documents folder — use Share to export")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
    }
    #else
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("PDF Output")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Picker("", selection: $output.useCustomOutputLocation) {
                Text("First font's folder").tag(false)
                Text("Custom location").tag(true)
            }
            .radioGroupPickerStyle()
            .labelsHidden()
            .onChange(of: output.useCustomOutputLocation) { _ in
                state.schedulePersistPublic(notifyPreview: false)
            }

            if output.useCustomOutputLocation {
                HStack {
                    Text(output.customOutputLocation.isEmpty ? "No folder selected" : (output.customOutputLocation as NSString).lastPathComponent)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .foregroundStyle(output.customOutputLocation.isEmpty ? .tertiary : .primary)
                        .font(.caption)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button("Browse…") {
                        showFolderPicker = true
                    }
                    .controlSize(.small)
                }
                .fileImporter(
                    isPresented: $showFolderPicker,
                    allowedContentTypes: [.folder]
                ) { result in
                    if case .success(let url) = result {
                        output.customOutputLocation = url.path
                        state.schedulePersistPublic()
                    }
                }
            } else {
                HStack {
                    Text(output.outputDirectory.isEmpty ? " " : (output.outputDirectory as NSString).lastPathComponent)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .foregroundStyle(.tertiary)
                        .font(.caption)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button("Browse…") {}
                        .controlSize(.small)
                        .hidden()
                }
            }
        }
    }
    #endif
}

// MARK: - BaselineFontSection

struct BaselineFontSection: View {
    @EnvironmentObject var state: AppState
    @Binding var baselineFontPath: String
    @Binding var baselineFontBookmark: Data?
    @State private var showFontPicker = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Baseline Font (old version)")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack {
                Text(baselineFontPath.isEmpty ? "No font selected" : (baselineFontPath as NSString).lastPathComponent)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(baselineFontPath.isEmpty ? .tertiary : .primary)
                    .font(.caption)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button("Browse…") { showFontPicker = true }
                    .controlSize(.small)
            }
            .fileImporter(
                isPresented: $showFontPicker,
                allowedContentTypes: fontFileContentTypes
            ) { result in
                if case .success(let url) = result {
                    // Bookmark while the picker's scope is active, then keep
                    // a session-long scope open via the access store — the
                    // engine re-reads the baseline file on every render.
                    let accessed = url.startAccessingSecurityScopedResource()
                    let ref = FontFileReference(url: url)
                    if accessed { url.stopAccessingSecurityScopedResource() }
                    FontAccessStore.shared.restoreAccess(to: ref)
                    baselineFontPath = ref.path
                    baselineFontBookmark = ref.bookmark
                    state.schedulePersistPublic()
                }
            }

            Text("Old in red, new in blue; matching outlines read near-black.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }
}

// MARK: - VersionCustomTextSection

/// Text input for the Version Comparison proof: a plain editor with the
/// "Sample Text" presets above it. Leaving it empty falls back to
/// auto-generated text. No markup (a two-font overlay has no single font for
/// inline style switches).
struct VersionCustomTextSection: View {
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Custom Text")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            PlainTextEditor(text: $text)
                .frame(minHeight: 120)
                .border(Color.secondary.opacity(0.3))
            Text("Leave empty to auto-generate text.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }
}

/// Editor for proofs that ship a built-in text: shows that text until the
/// user changes it. An empty stored value means "the built-in text", so
/// clearing the editor (or Reset) restores it.
struct PremadeTextSection: View {
    @Binding var text: String
    let premade: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Text")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                if !text.isEmpty {
                    Button("Reset") { text = "" }
                        .font(.caption)
                }
            }
            PlainTextEditor(text: Binding(
                get: { text.isEmpty ? premade : text },
                set: { text = $0 == premade ? "" : $0 }
            ))
            .frame(minHeight: 120)
            .border(Color.secondary.opacity(0.3))
            Text("Edit to use your own text. Reset restores the built-in one.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }
}

// MARK: - NumericSetting

struct NumericSetting: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let unit: String?

    @State private var isDragging = false
    @State private var dragStartValue: Double = 0

    init(label: String, value: Binding<Double>, range: ClosedRange<Double>, step: Double = 1, unit: String? = nil) {
        self.label = label
        self._value = value
        self.range = range
        self.step = step
        self.unit = unit
    }

    // Convenience for Int bindings
    init(label: String, value: Binding<Int>, range: ClosedRange<Int>, step: Int = 1, unit: String? = nil) {
        self.label = label
        self._value = Binding(
            get: { Double(value.wrappedValue) },
            set: { value.wrappedValue = Int($0) }
        )
        self.range = Double(range.lowerBound)...Double(range.upperBound)
        self.step = Double(step)
        self.unit = unit
    }

    /// Shift = coarse, Option = fine (modifier keys are a macOS affordance).
    private var dragMultiplier: Double {
        #if os(macOS)
        if NSEvent.modifierFlags.contains(.shift) { return 3.0 }
        if NSEvent.modifierFlags.contains(.option) { return 0.05 }
        #endif
        return 0.3
    }

    var body: some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .onHover { hovering in
                    #if os(macOS)
                    if hovering {
                        NSCursor.resizeLeftRight.push()
                    } else {
                        NSCursor.pop()
                    }
                    #endif
                }
                .gesture(
                    DragGesture(minimumDistance: 3)
                        .onChanged { gesture in
                            if !isDragging {
                                isDragging = true
                                dragStartValue = value
                                #if os(macOS)
                                NSCursor.hide()
                                #endif
                            }
                            let delta = Double(gesture.translation.width) * step * dragMultiplier
                            let raw = min(max(dragStartValue + delta, range.lowerBound), range.upperBound)
                            let snap = step >= 1 ? (raw * 10).rounded() / 10 : (raw / step).rounded() * step
                            value = snap
                        }
                        .onEnded { _ in
                            isDragging = false
                            #if os(macOS)
                            NSCursor.unhide()
                            #endif
                        }
                )
            Spacer()
            HStack(spacing: 4) {
                HStack(spacing: 0) {
                    TextField("", value: $value, format: .number)
                        .font(.system(.body, design: .monospaced))
                        .textFieldStyle(.plain)
                        .frame(width: 50)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                    if let unit {
                        Text(unit)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Color.primary.opacity(0.03))
                    }
                }
                .background(Color.white.opacity(0.55))
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.primary.opacity(0.12), lineWidth: 0.5))

                VStack(spacing: 0) {
                    Button {
                        value = min(value + step, range.upperBound)
                    } label: {
                        Image(systemName: "chevron.up")
                            .font(.system(size: 8, weight: .bold))
                            .frame(width: 18, height: 14)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Divider().frame(width: 12)
                    Button {
                        value = max(value - step, range.lowerBound)
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8, weight: .bold))
                            .frame(width: 18, height: 14)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .foregroundStyle(.secondary)
                .background(Color.white.opacity(0.35))
                .clipShape(RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.primary.opacity(0.1), lineWidth: 0.5))
            }
        }
    }
}

// MARK: - AlignmentPicker

struct AlignmentPicker: View {
    @Binding var alignment: String

    private let options: [(value: String, icon: String, label: String)] = [
        ("left", "text.alignleft", "Left"),
        ("center", "text.aligncenter", "Center"),
        ("right", "text.alignright", "Right"),
        ("justified", "text.justify.leading", "Justified"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Alignment")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Picker("", selection: $alignment) {
                ForEach(options, id: \.value) { option in
                    Image(systemName: option.icon)
                        .help(option.label)
                        .tag(option.value)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }
}

// MARK: - GenerationSlider

/// An integer-backed slider with end captions, matching the Word Diversity
/// control's look in the Text Generation group.
struct GenerationSlider: View {
    let label: String
    let leading: String
    let trailing: String
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(label)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(value)")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }
            HStack(spacing: 6) {
                Text(leading)
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
                Slider(
                    value: Binding(
                        get: { Double(value) },
                        set: { value = Int($0.rounded()) }
                    ),
                    in: Double(range.lowerBound)...Double(range.upperBound),
                    step: 1
                )
                .controlSize(.small)
                Text(trailing)
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

// MARK: - TextPresetsSection

struct TextPresetsSection: View {
    @Binding var customText: String
    var language: String = "en"
    @EnvironmentObject var engine: ProofEngine
    @EnvironmentObject var fonts: FontState
    @State private var showWikipedia = false

    private static let kerningPairs = """
    AV AW AY Av Aw Ay Ke Ko KO LT LV LW LY Ly Pa Pe Po P. P,
    Ta Te To Tr Ts Tw Ty T. T, Va Ve Vo V. V, Wa We Wo Ya Ye Yo
    f. f, ff fi fl r. r, rn ry v. v, w. y. “A” ‘y’ (j) [Q] {g}
    To wave the Yacht away. Affluent fjords; Pavlov's TV. 7/8 1.5
    """

    private static let numerals = """
    0123456789 0123456789
    1,234,567.89  $1,234.56  €9.99  £42  ¥1000  №7  100%  3.14159
    ½ ⅓ ¼ ⅔ ¾ ⅛ ⅜ ⅝ ⅞  1/2 3/4  2³ x² H₂O  10⁶  -40°C +98.6°F
    (012) 345-6789  ID #00427  Vol. 12, No. 3, pp. 45–67  2024–2026
    a¹ b² c³  MMXXIV  0O1lI  8B 5S 2Z 6G  $0.00 0.00€
    """

    private static let pangrams = """
    The quick brown fox jumps over the lazy dog.
    Pack my box with five dozen liquor jugs.
    How vexingly quick daft zebras jump.
    Waltz, nymph, for quick jigs vex Bud.
    Sphinx of black quartz, judge my vow.
    Crazy Fredericka bought many very exquisite opal jewels.
    Grumpy wizards make toxic brew for the evil queen and jack.
    Jackdaws love my big sphinx of quartz.
    """

    private static let diacritics = """
    Ångström Böhm Çelik Dürr Ëlde Frühling Gödel Hölderlin Île José Kühn Löwe Müller Nürnberg Ökologie Pärnu Québec Röntgen Schröder Töpfer Über Västerås Wörther Xérès Yvré Zürich
    àbcèfghìjklmnòpqrstùvwxyz
    áéíóúàèìòù äëïöü âêîôû ãñõ åø çšž ðþ ŀ ñ
    Ąą Ćć Ęę Łł Ńń Óó Śś Źź Żż
    Ăă Ââ Îî Șș Țț
    Āā Ēē Ģģ Ķķ Ļļ Ņņ
    """

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Sample Text")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            FlowLayout(spacing: 4) {
                presetButton("Pangrams") { customText = Self.pangrams }
                presetButton("Kerning") { customText = Self.kerningPairs }
                presetButton("Numerals") { customText = Self.numerals }
                presetButton("Punctuation") { customText = PremadeTexts.additionalSmallText }
                presetButton("Diacritics") { customText = Self.diacritics }
                presetButton("Random Words") {
                    guard let path = fonts.enabledFontPaths.first else { return }
                    customText = engine.generateRandomWords(fontPath: path)
                }
                presetButton("Wikipedia") { showWikipedia = true }
                    .popover(isPresented: $showWikipedia) {
                        WikipediaPopover(customText: $customText, proofLanguage: language, isPresented: $showWikipedia)
                    }
                presetButton("Clipboard") {
                    if let str = pasteboardString() {
                        customText = str
                    }
                }
            }
        }
    }

    private func presetButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 10.5))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
        .background(Color.white.opacity(0.55))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.primary.opacity(0.12), lineWidth: 0.5))
    }
}

private struct FlowLayout: Layout {
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > width && x > 0 {
                y += rowHeight + spacing
                x = 0
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x: CGFloat = bounds.minX
        var y: CGFloat = bounds.minY
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: .unspecified)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - DirectionPicker

struct DirectionPicker: View {
    @Binding var direction: String

    private let options: [(value: String, icon: String, label: String)] = [
        ("ltr", "arrow.right", "Left to Right"),
        ("auto", "arrow.left.and.right", "Auto (follow script)"),
        ("rtl", "arrow.left", "Right to Left"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Direction")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Picker("", selection: $direction) {
                ForEach(options, id: \.value) { option in
                    Image(systemName: option.icon)
                        .help(option.label)
                        .tag(option.value)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }
}

// MARK: - CategoryCheckboxes

struct CategoryCheckboxes: View {
    @Binding var categories: CategorySettings

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Categories")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Toggle("Uppercase", isOn: $categories.uppercaseBase)
                .checkboxToggleStyle()
            Toggle("Lowercase", isOn: $categories.lowercaseBase)
                .checkboxToggleStyle()
            Toggle("Numbers & Symbols", isOn: $categories.numbersSymbols)
                .checkboxToggleStyle()
            Toggle("Punctuation", isOn: $categories.punctuation)
                .checkboxToggleStyle()
            Toggle("Accented", isOn: $categories.accented)
                .checkboxToggleStyle()
        }
    }
}

// MARK: - SubstitutionCheckboxes

struct SubstitutionCheckboxes: View {
    @Binding var features: [SubstitutionFeature]
    var fontPath: String?

    @State private var featureNames: [String: String] = [:]

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("OpenType Substitutions")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.top, 4)
            if features.isEmpty {
                Text("Load a font with GSUB substitutions to see categories")
                    .foregroundStyle(.tertiary)
                    .font(.caption)
            } else {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 4) {
                    ForEach($features) { $feature in
                        Toggle(isOn: $feature.enabled) {
                            if let name = featureNames[feature.tag] {
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(feature.tag)
                                    Text(name)
                                        .font(.system(size: 8.5))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            } else {
                                Text(feature.tag)
                            }
                        }
                        .checkboxToggleStyle()
                    }
                }
            }
        }
        .task(id: fontPath) {
            featureNames = fontPath.map { OTFeatureNames.stylisticSetNames(fontPath: $0) } ?? [:]
        }
    }
}

// MARK: - CustomTextSection

struct CustomTextSection: View {
    @Binding var text: String
    @Binding var markupEnabled: Bool
    @Binding var generateOnce: Bool
    let showGenerateOnce: Bool
    var showMarkup: Bool = true
    @State private var showMarkupHelp = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Custom Text")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            PlainTextEditor(text: $text)
                .frame(minHeight: 150)
                .border(Color.secondary.opacity(0.3))
            if showMarkup {
                HStack {
                    Toggle("Enable Markup", isOn: $markupEnabled)
                        .checkboxToggleStyle()
                    Button {
                        showMarkupHelp.toggle()
                    } label: {
                        Image(systemName: "questionmark.circle")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Markup syntax help")
                    .popover(isPresented: $showMarkupHelp, arrowEdge: .trailing) {
                        MarkupHelpPopover()
                    }
                }
            }
            if showGenerateOnce {
                Toggle("Generate Once (use default font only)", isOn: $generateOnce)
                    .checkboxToggleStyle()
            }
        }
    }
}

// MARK: - MarkupHelpPopover

private struct MarkupHelpPopover: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("Markup Syntax")
                    .font(.headline)

                Group {
                    syntaxRow("# Heading", "Large heading")
                    syntaxRow("## Subheading", "Smaller heading")
                    syntaxRow("**bold**", "Bold text")
                    syntaxRow("*italic*", "Italic text")
                    syntaxRow("***bold italic***", "Bold + italic")
                }

                Divider()

                Text("Attribute Spans")
                    .font(.subheadline)
                    .fontWeight(.semibold)

                Group {
                    syntaxRow("[text]{size:24}", "Custom font size")
                    syntaxRow("[text]{style:Bold}", "Named font style")
                    syntaxRow("[text]{wght:700}", "Variable font axis")
                    syntaxRow("[text]{color:#FF0000}", "Text color (hex)")
                    syntaxRow("[text]{tracking:2}", "Custom tracking")
                    syntaxRow("[text]{feat:smcp,onum}", "OpenType features")
                }

                Text("Combine attributes with commas:")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("[text]{size:18, wght:600, color:#333}")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)

                Divider()

                Text("Breaks")
                    .font(.subheadline)
                    .fontWeight(.semibold)

                Group {
                    syntaxRow("#pagebreak()", "Page break (on its own line)")
                    syntaxRow("#colbreak()", "Column break (on its own line)")
                }

                Divider()

                Text("Escaping")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Use \\ before special characters: \\* \\# \\[ \\] \\{ \\}")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .frame(width: 300, height: 420)
    }

    private func syntaxRow(_ syntax: String, _ description: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(syntax)
                .font(.system(.caption, design: .monospaced))
                .frame(width: 160, alignment: .leading)
            Text(description)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - OTFeaturesSection

struct OTFeaturesSection: View {
    @Binding var features: [OTFeature]
    var isSpacingProof: Bool = false
    var fontPath: String?

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    // Populated by .task(id: fontPath) below. As computed properties these ran
    // the full Rust GSUB analysis on every body evaluation — i.e. on every
    // slider tick and keystroke that touched the proof settings.
    @State private var defaultVariations: [String: Double]?
    @State private var featureSamples: [String: String] = [:]
    @State private var featureNames: [String: String] = [:]

    private func computeDefaultVariations() -> [String: Double]? {
        guard let path = fontPath else { return nil }
        guard let ctFont = FontLoader.makeFont(path: path, size: 13, features: nil, variations: nil) else { return nil }
        guard let axes = CTFontCopyVariationAxes(ctFont) as? [[String: Any]] else { return nil }
        var defaults: [String: Double] = [:]
        for axis in axes {
            guard let identifier = axis[kCTFontVariationAxisIdentifierKey as String] as? Int,
                  let defaultValue = axis[kCTFontVariationAxisDefaultValueKey as String] as? Double else { continue }
            let tag = FontLoader.axisIDToTag(identifier)
            defaults[tag] = defaultValue
        }
        return defaults.isEmpty ? nil : defaults
    }

    private func computeFeatureSamples(variations: [String: Double]?) -> [String: String] {
        guard let path = fontPath else { return [:] }
        let subs = SubstitutionBridge.getSubstitutions(fontPath: path)
        let baseFont = FontLoader.makeFont(path: path, size: 13, features: nil, variations: variations)

        var samples: [String: String] = [:]
        for feature in subs {
            let tag = feature.tag
            let viable = feature.entries.filter { !$0.inputText.isEmpty }
            switch tag {
            case "calt":
                samples[tag] = pickCaltSample(feature.entries)
            case "ordn", "sinf", "subs", "sups", "numr", "dnom":
                if let latin = viable.first(where: { Self.isLatinText($0.inputText) }) {
                    samples[tag] = "x" + String(latin.inputText.prefix(3))
                } else if let entry = viable.first {
                    let prefix: String = Self.isArabicText(entry.inputText) ? "\u{0628}" : "x"
                    samples[tag] = prefix + String(entry.inputText.prefix(3))
                }
            case "case":
                samples[tag] = pickCaseSample(feature.entries)
            case "frac":
                if viable.contains(where: { Self.isLatinText($0.inputText) }) || viable.isEmpty {
                    samples[tag] = "1/2"
                } else {
                    samples[tag] = "\u{0661}/\u{0662}"
                }
            case "tnum", "pnum", "onum", "lnum":
                break
            default:
                if let latin = viable.first(where: { Self.isLatinText($0.inputText) }) {
                    samples[tag] = String(latin.inputText.prefix(4))
                } else if let entry = viable.first {
                    samples[tag] = String(entry.inputText.prefix(4))
                }
            }
        }

        if let font = baseFont {
            if samples["mark"] == nil {
                if let m = findCombiningMark(in: font, from: Self.combiningMarks) {
                    samples["mark"] = "a\(m)"
                } else if let m = findCombiningMark(in: font, from: Self.arabicCombiningMarks),
                          let base = findFirstChar(in: font, from: Self.arabicBaseChars) {
                    samples["mark"] = "\(base)\(m)"
                }
            }
            if samples["mkmk"] == nil {
                let marks = findTwoCombiningMarks(in: font, from: Self.combiningMarks)
                if marks.count == 2 {
                    samples["mkmk"] = "a\(marks[0])\(marks[1])"
                } else {
                    let aMarks = findTwoCombiningMarks(in: font, from: Self.arabicCombiningMarks)
                    if aMarks.count == 2, let base = findFirstChar(in: font, from: Self.arabicBaseChars) {
                        samples["mkmk"] = "\(base)\(aMarks[0])\(aMarks[1])"
                    }
                }
            }
        }

        return samples
    }

    private func pickCaltSample(_ entries: [SubstitutionBridge.Entry]) -> String? {
        let viable = entries.filter { !$0.inputText.isEmpty }
        if viable.isEmpty { return nil }

        func buildSample(_ e: SubstitutionBridge.Entry) -> String {
            var s = ""
            if !e.backtrackText.isEmpty { s += String(e.backtrackText.suffix(2)) }
            s += String(e.inputText.prefix(3))
            if !e.lookaheadText.isEmpty { s += String(e.lookaheadText.prefix(2)) }
            return s
        }

        let alphabetic = viable.filter { $0.inputText.first?.isLetter == true }
        let pool = alphabetic.isEmpty ? viable : alphabetic

        let lowercaseWithLowercaseCtx = pool.first { e in
            guard let first = e.inputText.first, first.isLowercase else { return false }
            let ctx = e.backtrackText + e.lookaheadText
            return !ctx.isEmpty && ctx.contains(where: { $0.isLowercase })
        }
        if let e = lowercaseWithLowercaseCtx { return buildSample(e) }

        let uppercaseWithUppercaseCtx = pool.first { e in
            guard let first = e.inputText.first, first.isUppercase else { return false }
            let ctx = e.backtrackText + e.lookaheadText
            return !ctx.isEmpty && ctx.contains(where: { $0.isUppercase })
        }
        if let e = uppercaseWithUppercaseCtx { return buildSample(e) }

        if let e = pool.first(where: { !($0.backtrackText + $0.lookaheadText).isEmpty }) {
            return buildSample(e)
        }
        return buildSample(pool[0])
    }

    private func pickCaseSample(_ entries: [SubstitutionBridge.Entry]) -> String? {
        let viable = entries.filter { !$0.inputText.isEmpty }
        if viable.isEmpty { return nil }

        let preferredContexts: [Character] = ["\u{00BF}", "[", "-"]
        let inputTexts = Set(viable.map { String($0.inputText.prefix(1)) })

        for ctx in preferredContexts {
            if inputTexts.contains(String(ctx)) {
                return String(ctx) + "H"
            }
        }
        return String(viable[0].inputText.prefix(2)) + "H"
    }

    private static let combiningMarks: [Character] = [
        "\u{0301}", "\u{0300}", "\u{0302}", "\u{030C}",
        "\u{0308}", "\u{0303}", "\u{0307}", "\u{0327}",
        "\u{0306}", "\u{030A}", "\u{0304}", "\u{030B}",
    ]

    private static let arabicCombiningMarks: [Character] = [
        "\u{064E}", "\u{064F}", "\u{0650}", "\u{0651}",
        "\u{0652}", "\u{064B}", "\u{064C}", "\u{064D}",
    ]

    private static let arabicBaseChars: [Character] = [
        "\u{0628}", "\u{062A}", "\u{0646}", "\u{0627}",
    ]

    private static func isLatinText(_ text: String) -> Bool {
        text.unicodeScalars.contains { s in
            (0x0041...0x005A).contains(s.value) ||
            (0x0061...0x007A).contains(s.value) ||
            (0x0030...0x0039).contains(s.value)
        }
    }

    private static func isArabicText(_ text: String) -> Bool {
        text.unicodeScalars.contains { s in
            (0x0600...0x06FF).contains(s.value) ||
            (0xFB50...0xFDFF).contains(s.value) ||
            (0xFE70...0xFEFF).contains(s.value)
        }
    }

    private func findCombiningMark(in font: CTFont, from marks: [Character]) -> Character? {
        marks.first { FontLoader.fontContains(font, characters: String($0)) }
    }

    private func findTwoCombiningMarks(in font: CTFont, from marks: [Character]) -> [Character] {
        var found: [Character] = []
        for mark in marks {
            if FontLoader.fontContains(font, characters: String(mark)) {
                found.append(mark)
                if found.count == 2 { break }
            }
        }
        return found
    }

    private func findFirstChar(in font: CTFont, from chars: [Character]) -> Character? {
        chars.first { FontLoader.fontContains(font, characters: String($0)) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("OpenType Features")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if features.isEmpty {
                Text("Load a font to see available features")
                    .foregroundStyle(.tertiary)
                    .font(.caption)
            } else {
                LazyVGrid(columns: columns, spacing: 5) {
                    ForEach($features) { $feature in
                        OTFeaturePill(
                            feature: $feature,
                            forceOff: isSpacingProof && feature.tag == "kern",
                            fontPath: fontPath,
                            defaultVariations: defaultVariations,
                            featureSample: featureSamples[feature.tag],
                            featureName: featureNames[feature.tag]
                        )
                    }
                }
            }
        }
        .task(id: fontPath) {
            defaultVariations = computeDefaultVariations()
            featureSamples = computeFeatureSamples(variations: defaultVariations)
            featureNames = fontPath.map { OTFeatureNames.stylisticSetNames(fontPath: $0) } ?? [:]
        }
    }
}

// MARK: - OTFeaturePill

private struct OTFeaturePill: View {
    @Binding var feature: OTFeature
    var forceOff: Bool = false
    var fontPath: String?
    var defaultVariations: [String: Double]?
    var featureSample: String?
    var featureName: String?

    private var isActive: Bool { !forceOff && feature.enabled }

    private var featureFont: Font? {
        guard let path = fontPath else { return nil }
        guard let ctFont = FontLoader.makeFont(
            path: path, size: 13,
            features: [feature.tag: true],
            variations: defaultVariations
        ) else { return nil }
        #if os(macOS)
        return Font(ctFont as NSFont)
        #else
        return Font(ctFont as UIFont)
        #endif
    }

    var body: some View {
        Button {
            if !forceOff { feature.enabled.toggle() }
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(isActive ? Color.dograyPurple : Color.primary.opacity(0.15))
                    .frame(width: 5, height: 5)
                VStack(alignment: .leading, spacing: 1) {
                    Text(forceOff ? "\(feature.tag) (off)" : feature.tag)
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    if let featureName {
                        Text(featureName)
                            .font(.system(size: 8.5))
                            .foregroundStyle(isActive ? Color.white.opacity(0.75) : Color.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Text(featureSample ?? fallbackSampleText(for: feature.tag))
                    .font(featureFont ?? .system(size: 13))
                    .foregroundStyle(isActive ? .white.opacity(0.9) : Color.secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(isActive ? Color.dograyPurple : Color.secondary.opacity(0.08))
            .foregroundStyle(isActive ? Color.white : Color.primary)
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7)
                .stroke(isActive ? Color.clear : Color.primary.opacity(0.1), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .disabled(forceOff)
    }

    private func fallbackSampleText(for tag: String) -> String {
        switch tag {
        case "kern": return "AV"
        case "liga": return "fi"
        case "calt": return "e.g"
        case "dlig": return "st"
        case "ccmp": return "a\u{0308}"
        case "mark": return "a\u{0301}"
        case "mkmk": return "a\u{0302}\u{0301}"
        case "tnum", "pnum": return "123"
        case "onum", "lnum": return "123"
        case "frac": return "1/2"
        case "numr": return "x123"
        case "dnom": return "x123"
        case "sinf": return "x1"
        case "sups": return "x1"
        case "subs": return "x1"
        case "ordn": return "x1a"
        case "smcp": return "Abc"
        case "c2sc": return "ABC"
        case "swsh": return "Q"
        case "locl": return "Abc"
        case "rlig": return "\u{0644}\u{0627}"
        case "rclt": return "Abc"
        case "aalt": return "Aa"
        case "zero": return "0"
        case "case": return "H()"
        case "cpsp": return "AB"
        case "salt": return "a"
        case "titl": return "Abc"
        case "cswh": return "e"
        default:
            if tag.hasPrefix("ss") { return "a" }
            if tag.hasPrefix("cv") { return "a" }
            return "Aa"
        }
    }
}
