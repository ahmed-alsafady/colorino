import Foundation

/// A minimal element tree built with Foundation's XMLParser.
struct XMLElementNode {
    var name: String
    var namespaceURI: String?
    var attributes: [String: String]
    var children: [XMLElementNode] = []
    var text = ""
    var line: Int
}

enum XMLTreeError: Error {
    case security(code: String, message: String)
    case malformed(String)
}

/// Builds the tree. External entities are never resolved; any DOCTYPE or
/// entity declaration and any processing instruction is rejected.
final class XMLTreeBuilder: NSObject, XMLParserDelegate {
    private var stack: [XMLElementNode] = []
    private var root: XMLElementNode?
    private var securityError: XMLTreeError?

    static func parse(_ data: Data) throws(XMLTreeError) -> XMLElementNode {
        // DOCTYPE without an internal subset triggers no delegate callback, so
        // look for it before handing the bytes to the parser.
        if let text = String(data: data, encoding: .utf8) {
            let upper = text.uppercased()
            if upper.contains("<!DOCTYPE") || upper.contains("<!ENTITY") {
                throw .security(code: "xml.doctype", message: "DOCTYPE declarations (and entities) are not allowed.")
            }
        } else {
            throw .malformed("The file is not UTF-8 text.")
        }
        let builder = XMLTreeBuilder()
        let parser = XMLParser(data: data)
        parser.shouldResolveExternalEntities = false
        parser.shouldProcessNamespaces = true
        parser.shouldReportNamespacePrefixes = false
        parser.delegate = builder
        let ok = parser.parse()
        if let error = builder.securityError { throw error }
        guard ok, let root = builder.root else {
            throw .malformed(parser.parserError?.localizedDescription ?? "Not well-formed XML.")
        }
        return root
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        stack.append(XMLElementNode(name: elementName, namespaceURI: namespaceURI, attributes: attributeDict, line: parser.lineNumber))
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        guard let element = stack.popLast() else { return }
        if stack.isEmpty {
            root = element
        } else {
            stack[stack.count - 1].children.append(element)
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, !stack.isEmpty { stack[stack.count - 1].text += trimmed }
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        let trimmed = (String(data: CDATABlock, encoding: .utf8) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, !stack.isEmpty { stack[stack.count - 1].text += trimmed }
    }

    func parser(_ parser: XMLParser, foundProcessingInstructionWithTarget target: String, data: String?) {
        if securityError == nil {
            securityError = .security(code: "xml.processing_instruction", message: "Processing instruction <?\(target)?> is not allowed.")
        }
    }

    func parser(_ parser: XMLParser, foundInternalEntityDeclarationWithName name: String, value: String?) {
        securityError = .security(code: "xml.doctype", message: "Entity declarations are not allowed.")
        parser.abortParsing()
    }

    func parser(_ parser: XMLParser, foundExternalEntityDeclarationWithName name: String, publicID: String?, systemID: String?) {
        securityError = .security(code: "xml.doctype", message: "Entity declarations are not allowed.")
        parser.abortParsing()
    }
}
