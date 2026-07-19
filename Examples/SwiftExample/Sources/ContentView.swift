import PDFKit
import SwiftUI
import FoqosTectonicRuntime

private let sampleDocument = #"""
\documentclass{article}
\usepackage{amsmath,amssymb}
\begin{document}
\section*{Offline Tectonic from Swift}
This PDF was compiled entirely inside the application process.
\[
  \int_0^1 x^2\,dx = \frac{1}{3}
\]
\end{document}
"""#

struct ContentView: View {
    @State private var source = sampleDocument
    @State private var document: PDFDocument?
    @State private var errorMessage: String?
    @State private var isCompiling = false

    var body: some View {
        NavigationView {
            VStack(spacing: 12) {
                TextEditor(text: $source)
                    .font(.system(.body, design: .monospaced))
                    .border(Color.secondary.opacity(0.4))
                    .frame(minHeight: 220)

                Button(isCompiling ? "Compiling" : "Compile offline") {
                    compile()
                }
                .buttonStyle(.borderedProminent)
                .disabled(isCompiling)

                if let errorMessage {
                    ScrollView {
                        Text(errorMessage)
                            .foregroundColor(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                }

                if let document {
                    PDFKitView(document: document)
                }
            }
            .padding()
            .navigationTitle("Foqos Tectonic")
        }
    }

    private func compile() {
        isCompiling = true
        errorMessage = nil
        Task {
            do {
                let data = try await FoqosTectonicCompiler.compile(input: source)
                guard let result = PDFDocument(data: data) else {
                    throw FoqosTectonicError(
                        code: 2,
                        message: "The returned data is not a PDF."
                    )
                }
                document = result
            } catch {
                document = nil
                errorMessage = error.localizedDescription
            }
            isCompiling = false
        }
    }
}

private struct PDFKitView: UIViewRepresentable {
    let document: PDFDocument

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        view.document = document
    }
}
