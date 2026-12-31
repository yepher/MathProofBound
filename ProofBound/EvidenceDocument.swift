import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    static let leanSource = UTType(filenameExtension: "lean", conformingTo: .plainText) ?? .plainText
}

struct EvidenceDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    static var writableContentTypes: [UTType] { [.plainText, .leanSource, .challenge] }
    let text: String

    init(result: SearchResult) {
        self.init(text: result.evidenceReport)
    }

    init(text: String) {
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents,
              let text = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.text = text
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}
