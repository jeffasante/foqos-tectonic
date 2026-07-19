import XCTest
@testable import FoqosTectonicRuntime

final class FoqosTectonicRuntimeTests: XCTestCase {
    func testCompilesAMathDocumentOffline() throws {
        let source = #"""
        \documentclass{article}
        \usepackage{amsmath}
        \begin{document}
        \[
          \int_0^1 x^2\,dx = \frac{1}{3}
        \]
        \end{document}
        """#

        let pdf = try FoqosTectonicCompiler.compileSynchronously(input: source)

        XCTAssertGreaterThan(pdf.count, 1_000)
        XCTAssertEqual(String(data: pdf.prefix(4), encoding: .ascii), "%PDF")
    }
}
