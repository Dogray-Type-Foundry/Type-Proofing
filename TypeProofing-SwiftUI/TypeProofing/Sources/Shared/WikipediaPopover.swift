import ProofCore
import SwiftUI

/// Takes a proof's text from a Wikipedia article, in any language Wikipedia
/// is written in. Articles are found by their English title and followed to
/// the chosen language, so the language needn't be one you can search in.
struct WikipediaPopover: View {
    @Binding var customText: String
    /// The proof's own language, used until one is chosen here.
    let proofLanguage: String
    @Binding var isPresented: Bool

    @AppStorage("wikipediaLanguage") private var storedLanguage = ""
    @AppStorage("wikipediaLength") private var length = WikipediaLength.excerpt
    @State private var languages: [WikipediaLanguage] = []
    @State private var choosingLanguage = false
    @State private var languageFilter = ""
    @State private var query = ""
    @State private var hits: [WikipediaHit] = []
    @State private var busy = false
    @State private var message: String?

    private var language: String {
        let wanted = storedLanguage.isEmpty ? proofLanguage : storedLanguage
        // A WordSiv vocabulary's language may have no Wikipedia.
        return languages.isEmpty || languages.contains { $0.code == wanted } ? wanted : "en"
    }

    private var languageName: String {
        languages.first { $0.code == language }?.name ?? language
    }

    private var filteredLanguages: [WikipediaLanguage] {
        guard !languageFilter.isEmpty else { return languages }
        return languages.filter {
            $0.name.localizedCaseInsensitiveContains(languageFilter)
                || $0.nativeName.localizedCaseInsensitiveContains(languageFilter)
                || $0.code.localizedCaseInsensitiveContains(languageFilter)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Wikipedia")
                .font(.headline)
            if choosingLanguage {
                languageList
            } else {
                articlePicker
            }
        }
        .padding(12)
        .frame(width: 320)
        .task {
            if let all = await WikipediaClient.languages() {
                languages = all
            } else {
                message = "Couldn't reach Wikipedia."
            }
        }
    }

    // MARK: Article

    private var articlePicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                choosingLanguage = true
            } label: {
                HStack {
                    Text("Language")
                    Spacer()
                    Text(languageName)
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(languages.isEmpty)

            Picker("Length", selection: $length) {
                ForEach(WikipediaLength.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            HStack {
                TextField("Search English Wikipedia", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { Task { await search() } }
                Button("Random") {
                    Task { await use { await WikipediaClient.randomArticle(language: language, length: length) } }
                }
            }
            .disabled(busy)

            if !hits.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(hits) { hit in
                            hitRow(hit)
                        }
                    }
                }
                .frame(maxHeight: 240)
                .disabled(busy)
            }

            if busy {
                ProgressView()
                    .controlSize(.small)
            } else if let message {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if language != "en" {
                Text("Search by English title; the article is fetched in \(languageName).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func hitRow(_ hit: WikipediaHit) -> some View {
        Button {
            guard let title = hit.localTitle else { return }
            Task { await use { await WikipediaClient.article(title, language: language, length: length) } }
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text(hit.title)
                if hit.localTitle != hit.title {
                    Text(hit.localTitle ?? "No \(languageName) version")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(hit.localTitle == nil)
    }

    // MARK: Language

    private var languageList: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                TextField("Filter languages", text: $languageFilter)
                    .textFieldStyle(.roundedBorder)
                Button("Cancel") { choosingLanguage = false }
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(filteredLanguages) { item in
                        Button {
                            choose(item)
                        } label: {
                            HStack {
                                Text(item.name)
                                Text(item.nativeName)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(item.code)
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                            .lineLimit(1)
                            .padding(.vertical, 3)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(height: 280)
        }
    }

    private func choose(_ item: WikipediaLanguage) {
        storedLanguage = item.code
        choosingLanguage = false
        languageFilter = ""
        hits = []       // their titles were followed to the language before
        if !query.isEmpty {
            Task { await search() }
        }
    }

    // MARK: Requests

    private func search() async {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, !busy else { return }
        busy = true
        message = nil
        if let found = await WikipediaClient.search(text, language: language) {
            hits = found
            if found.isEmpty { message = "No articles found." }
        } else {
            message = "Couldn't reach Wikipedia."
        }
        busy = false
    }

    private func use(_ fetch: () async -> String?) async {
        guard !busy else { return }
        busy = true
        message = nil
        if let text = await fetch() {
            customText = text
            isPresented = false
        } else {
            message = "Couldn't fetch an article in \(languageName)."
        }
        busy = false
    }
}
