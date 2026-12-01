import ProofCore
import SwiftUI
import UniformTypeIdentifiers

struct SidebarView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var engine: ProofEngine
    @EnvironmentObject var fonts: FontState
    @EnvironmentObject var ui: UIState
    @EnvironmentObject var page: PageState
    @EnvironmentObject var preview: PreviewState
    @EnvironmentObject var annotations: AnnotationStore

    var body: some View {
        VStack(spacing: 0) {
            if annotations.hasAnyAnnotations {
                AnnotationLockBanner()
            }
            ScrollView {
                VStack(spacing: 0) {
                    fontsSection
                        .disabled(annotations.hasAnyAnnotations)
                    Divider().padding(.horizontal, 12)
                    SidebarProofsSection()
                }
                .padding(.horizontal, 4)
            }
            .softScrollEdgeEffect()

            Divider()
            outputSection
                .disabled(annotations.hasAnyAnnotations)
            Divider()
            generateSection
        }
    }

    // MARK: - Fonts Section

    private var fontsSection: some View {
        VStack(spacing: 0) {
            CollapsibleSectionHeader(
                title: "FONTS",
                detail: "\(fonts.loadedFonts.count) loaded",
                expanded: $ui.fontsSectionExpanded
            )

            if ui.fontsSectionExpanded {
                VStack(alignment: .leading, spacing: 4) {
                    FontsSection()
                }
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, alignment: .topLeading)

                HStack {
                    HoverButton("Add Fonts", systemImage: "plus") {
                        ui.showFontPicker = true
                    }
                    .accessibilityIdentifier("add-fonts-button")
                    Spacer()
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }
        }
    }

    // MARK: - Output Section

    private var outputSection: some View {
        VStack(spacing: 0) {
            CollapsibleSectionHeader(title: "OUTPUT", detail: nil, expanded: $ui.outputSectionExpanded)

            if ui.outputSectionExpanded {
                VStack(spacing: 8) {
                    PDFOutputSection()

                    Picker("", selection: $page.pageFormat) {
                        ForEach(page.pageFormats, id: \.self) { format in
                            Text(format).tag(format)
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
            }
        }
    }

    // MARK: - Generate Section

    private var generateSection: some View {
        VStack(spacing: 10) {
            Button {
                Task { await generateProof() }
            } label: {
                HStack(spacing: 6) {
                    if engine.isGenerating {
                        ProgressView()
                            .controlSize(.small)
                    } else if state.isFinalPDFStale {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.yellow)
                    } else {
                        Image(systemName: "wand.and.rays")
                    }
                    Text("Generate Final PDF")
                }
                .frame(maxWidth: .infinity)
            }
            .controlSize(.large)
            .glassProminentButtonStyle()
            .tint(state.isFinalPDFStale ? .orange : .dograyPurple)
            .help(state.isFinalPDFStale ? "Final PDF is out of sync with current settings" : "Generate Final PDF")
            .disabled(engine.isGenerating || fonts.enabledFontPaths.isEmpty || ui.isMarkupActive)

            if engine.isGenerating {
                GenerationProgressView(progress: engine.generationProgress) {
                    engine.cancelGeneration()
                }
            } else {
                ProofRunSummaryCompact(summary: state.cachedRunSummary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    // MARK: - Generate

    private func generateProof() async {
        state.previewCoordinator?.pauseForFinalGeneration()
        state.persistState()
        let config = state.buildProofConfig()
        let capturedFingerprint = config.fingerprint()
        engine.refreshRunSummary(config: config)
        preview.finalPDFPath = nil
        preview.finalSections = []
        await Task.yield()
        if let result = await engine.generateProof(config: config) {
            preview.finalPDFPath = result.path
            preview.finalSections = result.sections
            if preview.previewPDFPath == nil {
                preview.previewPDFPath = result.path
                preview.previewSections = result.sections
            }
            state.refreshCurrentConfigFingerprint()
            // Record what this run was generated from unconditionally: if the
            // config changed mid-run the mismatch is exactly what makes
            // isFinalPDFStale flag the PDF as out of sync. (Leaving it nil
            // reported the first-ever run as fresh even when it wasn't.)
            preview.finalGeneratedConfigFingerprint = capturedFingerprint
        }
        // If the user entered markup while this ran, its pause must survive —
        // resuming would regenerate fragments under wet ink. Markup exit
        // resumes the pipeline itself.
        if !ui.isMarkupActive {
            state.previewCoordinator?.resumeAfterFinalGeneration()
        }
    }
}

// MARK: - Annotation Lock Banner

/// Shown while any section carries Pencil markup: fonts, axes, and page
/// format are locked so frozen pagination can never drift underneath the ink.
private struct AnnotationLockBanner: View {
    @EnvironmentObject var annotations: AnnotationStore
    @State private var confirmClearAll = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 1) {
                Text("Settings locked")
                    .font(.caption.weight(.medium))
                Text("Annotated proofs keep their exact layout")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Clear All") { confirmClearAll = true }
                .font(.caption)
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.09))
        .confirmationDialog(
            "Clear all annotations?",
            isPresented: $confirmClearAll,
            titleVisibility: .visible
        ) {
            Button("Clear All Annotations", role: .destructive) {
                withAnimation { annotations.clearAll() }
            }
        } message: {
            Text("All Pencil drawings and notes are discarded. Settings unlock.")
        }
    }
}

// MARK: - Proofs Section (isolated observation)

private struct SidebarProofsSection: View {
    @EnvironmentObject var proofs: ProofState
    @EnvironmentObject var fonts: FontState
    @EnvironmentObject var state: AppState
    @EnvironmentObject var ui: UIState
    @EnvironmentObject var annotations: AnnotationStore
    @State private var dragSourceIndex: Int?
    @State private var dropTargetIndex: Int?
    @State private var pendingAnnotatedDelete: ProofOption?
    @State private var pendingAnnotationClear: ProofOption?

    private var visibleProofs: [ProofOption] {
        if fonts.anyFontSupportsArabic { return proofs.proofOptions }
        return proofs.proofOptions.filter { option in
            !(proofs.registryByKey[option.baseType]?.isArabic ?? false)
        }
    }

    private func setEnabled(_ enabled: Bool, at index: Int) {
        proofs.proofOptions[index].enabled = enabled
        state.schedulePersistPublic(notifyPreview: false)
        state.previewCoordinator?.proofEnableChanged(proofID: proofs.proofOptions[index].id)
    }

    /// Annotated sections confirm first — deleting discards their markup.
    private func remove(_ option: ProofOption, at index: Int, isFrozen: Bool) {
        if isFrozen {
            pendingAnnotatedDelete = option
        } else {
            state.removeProofOption(at: IndexSet(integer: index))
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            CollapsibleSectionHeader(
                title: "PROOFS",
                detail: "\(proofs.proofOptions.filter(\.enabled).count) of \(visibleProofs.count)",
                expanded: $ui.proofsSectionExpanded
            )

            if ui.proofsSectionExpanded {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(visibleProofs) { option in
                        if let index = proofs.proofOptions.firstIndex(where: { $0.id == option.id }) {
                            let isFrozen = annotations.isSectionFrozen(option.id)
                            SidebarListRow(
                                name: option.name,
                                enabled: Binding(
                                    get: { proofs.proofOptions[index].enabled },
                                    set: { setEnabled($0, at: index) }
                                ),
                                isLast: option.id == visibleProofs.last?.id,
                                isLocked: isFrozen,
                                isSelected: proofs.selectedProof == option.id,
                                onRemove: { remove(option, at: index, isFrozen: isFrozen) },
                                onTap: {
                                    proofs.selectedProof = option.id
                                    state.requestPreviewNavigation(to: option.id)
                                },
                                onRename: { newName in
                                    state.renameProofOption(id: option.id, to: newName)
                                },
                                dragProvider: {
                                    dragSourceIndex = index
                                    return NSItemProvider(object: option.id.uuidString as NSString)
                                }
                            )
                            .contextMenu {
                                Button {
                                    state.duplicateProofOption(id: option.id)
                                } label: {
                                    Label("Duplicate", systemImage: "plus.square.on.square")
                                }
                                Button {
                                    setEnabled(!option.enabled, at: index)
                                } label: {
                                    Label(option.enabled ? "Disable" : "Enable",
                                          systemImage: option.enabled ? "eye.slash" : "eye")
                                }
                                Divider()
                                Button {
                                    state.moveProofOptions(from: IndexSet(integer: index), to: 0)
                                } label: {
                                    Label("Move to Top", systemImage: "arrow.up.to.line")
                                }
                                .disabled(index == 0)
                                Button {
                                    state.moveProofOptions(
                                        from: IndexSet(integer: index), to: proofs.proofOptions.count)
                                } label: {
                                    Label("Move to Bottom", systemImage: "arrow.down.to.line")
                                }
                                .disabled(index == proofs.proofOptions.count - 1)
                                Divider()
                                if isFrozen {
                                    Button(role: .destructive) {
                                        pendingAnnotationClear = option
                                    } label: {
                                        Label("Clear Annotations", systemImage: "pencil.slash")
                                    }
                                }
                                Button(role: .destructive) {
                                    remove(option, at: index, isFrozen: isFrozen)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                            .reorderDropIndicator(index: index, source: dragSourceIndex, target: dropTargetIndex)
                            #if os(macOS)
                            .onDrop(of: [.text], delegate: ProofDropDelegate(
                                state: state,
                                targetIndex: index,
                                dropTargetIndex: $dropTargetIndex
                            ))
                            #else
                            // DropDelegate callbacks are unreliable on touch
                            // platforms; the Transferable-based API is not.
                            .dropDestination(for: String.self) { items, _ in
                                dropTargetIndex = nil
                                guard let draggedID = items.first,
                                      let uuid = UUID(uuidString: draggedID),
                                      let fromIndex = proofs.proofOptions.firstIndex(where: { $0.id == uuid })
                                else { return false }
                                state.moveProofOptions(
                                    from: IndexSet(integer: fromIndex),
                                    to: index > fromIndex ? index + 1 : index
                                )
                                return true
                            } isTargeted: { targeting in
                                if targeting {
                                    dropTargetIndex = index
                                } else if dropTargetIndex == index {
                                    dropTargetIndex = nil
                                }
                            }
                            #endif
                        }
                    }
                }
                .padding(.vertical, 4)
                .confirmationDialog(
                    "Delete “\(pendingAnnotatedDelete?.name ?? "")”?",
                    isPresented: Binding(
                        get: { pendingAnnotatedDelete != nil },
                        set: { if !$0 { pendingAnnotatedDelete = nil } }
                    ),
                    titleVisibility: .visible
                ) {
                    Button("Delete Section & Annotations", role: .destructive) {
                        if let option = pendingAnnotatedDelete,
                           let index = proofs.proofOptions.firstIndex(where: { $0.id == option.id }) {
                            state.removeProofOption(at: IndexSet(integer: index))
                        }
                    }
                } message: {
                    Text("Deleting this section discards its annotations.")
                }
                .confirmationDialog(
                    "Clear annotations on “\(pendingAnnotationClear?.name ?? "")”?",
                    isPresented: Binding(
                        get: { pendingAnnotationClear != nil },
                        set: { if !$0 { pendingAnnotationClear = nil } }
                    ),
                    titleVisibility: .visible
                ) {
                    Button("Clear Annotations", role: .destructive) {
                        if let option = pendingAnnotationClear {
                            withAnimation { annotations.clearSection(option.id) }
                        }
                    }
                } message: {
                    Text("Pencil drawings and notes on this section are discarded. The section unlocks.")
                }

                HStack {
                    HoverButton("Add Proof", systemImage: "plus") {
                        ui.showAddProofSheet = true
                    }
                    .accessibilityIdentifier("add-proof-button")
                    .popover(isPresented: $ui.showAddProofSheet, arrowEdge: .top) {
                        AddProofPopover()
                    }
                    Spacer()
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }
        }
    }
}

// MARK: - Collapsible Section Header

struct CollapsibleSectionHeader: View {
    let title: String
    let detail: String?
    @Binding var expanded: Bool

    var body: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                expanded.toggle()
            }
        } label: {
            HStack {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.quaternary)
                    .rotationEffect(expanded ? .degrees(90) : .zero)
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .tracking(0.88)
                    .foregroundStyle(.secondary)
                Spacer()
                if let detail {
                    Text(detail)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Run Summary

private struct ProofRunSummaryCompact: View {
    let summary: ProofRunSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Label("\(summary.fontCount)", systemImage: "textformat")
                Label("\(summary.enabledProofCount)", systemImage: "doc.text")
                Label("\(summary.totalAxisInstances)", systemImage: "slider.horizontal.3")
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            if let warning = summary.warnings.first {
                Label(warning, systemImage: "exclamationmark.triangle")
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct GenerationProgressView: View {
    let progress: GenerationProgress?
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let progress {
                Text(progress.proofName)
                    .font(.caption)
                    .lineLimit(1)
                ProgressView(
                    value: Double(progress.proofIndex),
                    total: Double(max(progress.proofCount, 1))
                )
                Text("Font \(progress.fontIndex)/\(max(progress.fontCount, 1))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                ProgressView()
                    .controlSize(.small)
            }
            Button("Cancel", action: onCancel)
                .controlSize(.small)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Proof Reorder Drop Delegate

struct ProofDropDelegate: DropDelegate {
    let state: AppState
    let targetIndex: Int
    let dropTargetIndex: Binding<Int?>

    func dropEntered(info: DropInfo) {
        dropTargetIndex.wrappedValue = targetIndex
    }

    func dropExited(info: DropInfo) {
        if dropTargetIndex.wrappedValue == targetIndex {
            dropTargetIndex.wrappedValue = nil
        }
    }

    func performDrop(info: DropInfo) -> Bool {
        dropTargetIndex.wrappedValue = nil
        let providers = info.itemProviders(for: [.text])
        guard let provider = providers.first else { return false }
        provider.loadObject(ofClass: NSString.self) { item, _ in
            guard let draggedID = item as? String,
                  let uuid = UUID(uuidString: draggedID)
            else { return }
            Task { @MainActor in
                guard let fromIndex = state.proofs.proofOptions.firstIndex(where: { $0.id == uuid }) else { return }
                state.moveProofOptions(
                    from: IndexSet(integer: fromIndex),
                    to: targetIndex > fromIndex ? targetIndex + 1 : targetIndex
                )
            }
        }
        return true
    }

    func validateDrop(info: DropInfo) -> Bool {
        info.hasItemsConforming(to: [.text])
    }
}
